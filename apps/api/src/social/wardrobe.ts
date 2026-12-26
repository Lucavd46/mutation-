import { Body, Controller, Delete, Get, HttpCode, Injectable, Param, Patch, Post, Put, Req, Res } from '@nestjs/common';
import type { FastifyReply, FastifyRequest } from 'fastify';
import { createReadStream, mkdirSync, statSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join } from 'node:path';
import { RateLimit } from '../common/rate-limit';
import { retryOnConflict, TX } from '../common/retry';
import sharp, { type OutputInfo } from 'sharp';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { badRequest, Problem } from '../common/problem';
import { UUID_RE, V } from '../common/validate';
import { AuthUser, CurrentUser, ExpiredAsGuest, Public } from '../auth/auth.guard';
import { garmentInclude } from '../outfits/includes';
import { Access } from './access';
import { eraseFiles, releaseImported, UPLOAD_DIR } from './imported';

// Le type annoncé ne prouve rien : seuls ces trois décodeurs restent actifs, un SVG ou un AVIF déguisé est refusé (B-071).
sharp.block({ operation: ['VipsForeignLoad'] });
sharp.unblock({ operation: ['VipsForeignLoadJpeg', 'VipsForeignLoadPng', 'VipsForeignLoadWebp'] });

const MAX_BYTES = 8 * 1024 * 1024;
const MIME = ['image/jpeg', 'image/png', 'image/webp'];
const TICKET_MS = 15 * 60_000;
const ABANDONED_MS = 24 * 3600_000;
const MAX_WARDROBE = 300;
const MAX_DRAFTS = 50;
const notFoundUpload = () => new Problem(404, 'UPLOAD_NOT_FOUND', 'Fichier introuvable');
const notFoundGarment = () => new Problem(404, 'GARMENT_NOT_FOUND', 'Pièce introuvable');

@Injectable()
export class WardrobeService {
  constructor(private readonly db: PrismaService, private readonly present: Present, private readonly access: Access) {}

  // ---------------------------------------------------------------- uploads
  async createUpload(userId: string, body: any) {
    const v = new V(body);
    const kind = v.str('kind', { max: 30 });
    const mimeType = v.str('mimeType', { max: 30 });
    if (kind && kind !== 'garment_cutout') v.add('kind', 'ENUM');
    if (mimeType && !MIME.includes(mimeType)) v.add('mimeType', 'ENUM');
    if (body?.bytes !== undefined && (typeof body.bytes !== 'number' || body.bytes < 1 || body.bytes > MAX_BYTES)) v.add('bytes', 'RANGE');
    v.done();
    await this.purgeAbandoned(userId);
    // Anti-abus simple : 30 envois en attente au plus. Un ticket expiré ne compte plus.
    if ((await this.db.upload.count({ where: { ownerId: userId, status: 'PENDING', createdAt: { gte: new Date(Date.now() - TICKET_MS) } } })) >= 30) throw new Problem(429, 'UPLOAD_RATE_LIMITED', 'Trop d\'envois en attente');
    const id = crypto.randomUUID();
    const up = await this.db.upload.create({ data: { id, ownerId: userId, kind: 'GARMENT_CUTOUT', storageKey: `u/${userId}/${id}.webp`, mimeType: 'image/webp' } });
    return {
      upload: this.presentUpload(up), method: 'PUT', url: `/v1/uploads/${up.id}/content`,
      headers: { 'content-type': mimeType }, expiresAt: new Date(Date.now() + TICKET_MS).toISOString(),
    };
  }

  /** Envois de plus de 24 h jamais devenus une pièce : ligne et fichier effacés à l'envoi suivant (pas encore de tâche planifiée). */
  private async purgeAbandoned(userId: string) {
    const where = { ownerId: userId, kind: 'GARMENT_CUTOUT' as const, createdAt: { lt: new Date(Date.now() - ABANDONED_MS) }, garmentImages: { none: {} } };
    const old = await this.db.upload.findMany({ where, select: { id: true, storageKey: true }, take: 100 });
    if (!old.length) return;
    // La condition est relue à la suppression : une pièce créée entre-temps garde sa photo.
    const gone = new Set(old.map((u) => u.id));
    await this.db.upload.deleteMany({ where: { ...where, id: { in: [...gone] } } });
    (await this.db.upload.findMany({ where: { id: { in: [...gone] } }, select: { id: true } })).forEach((u) => gone.delete(u.id));
    eraseFiles(old.filter((u) => gone.has(u.id)).map((u) => u.storageKey));
  }

  private presentUpload(u: { id: string; status: string; width: number | null; height: number | null }) {
    return { id: u.id, status: u.status.toLowerCase(), width: u.width, height: u.height };
  }

  /**
   * Réception du fichier : orientation EXIF appliquée puis métadonnées supprimées (GPS !),
   * redimensionné à 1024 px, ré-encodé en WebP. Le détourage automatique n'est pas disponible
   * côté serveur au sprint 3 : la photo est recadrée par l'utilisateur sur le téléphone.
   */
  async putContent(userId: string, id: string, body: unknown, contentType?: string) {
    if (!UUID_RE.test(id)) throw notFoundUpload();
    const up = await this.db.upload.findUnique({ where: { id } });
    if (!up || up.ownerId !== userId) throw notFoundUpload();
    if (up.status !== 'PENDING') throw new Problem(409, 'UPLOAD_ALREADY_COMPLETED', 'Fichier déjà reçu');
    if (!Buffer.isBuffer(body) || !body.length) throw new Problem(400, 'UPLOAD_EMPTY', 'Fichier vide');
    if (!contentType || !MIME.includes(contentType.split(';')[0].trim())) throw new Problem(415, 'UPLOAD_TYPE_UNSUPPORTED', 'Format non pris en charge (JPEG, PNG, WebP)');
    let out: { data: Buffer; info: OutputInfo };
    try {
      out = await sharp(body, { limitInputPixels: 40_000_000 }).rotate()
        .resize({ width: 1024, height: 1024, fit: 'inside', withoutEnlargement: true })
        .webp({ quality: 86, alphaQuality: 100 }).toBuffer({ resolveWithObject: true });
    } catch {
      await this.db.upload.update({ where: { id }, data: { status: 'REJECTED', rejectedReason: 'DECODE_FAILED' } });
      throw new Problem(422, 'UPLOAD_INVALID_IMAGE', 'Image illisible');
    }
    const file = join(UPLOAD_DIR, up.storageKey);
    mkdirSync(join(file, '..'), { recursive: true });
    writeFileSync(file, out.data);
    const done = await this.db.upload.update({
      where: { id },
      data: { status: 'READY', bytes: out.data.length, width: out.info.width, height: out.info.height, sha256: createHash('sha256').update(out.data).digest('hex'), readyAt: new Date() },
    });
    return this.presentUpload(done);
  }

  async complete(userId: string, id: string) {
    if (!UUID_RE.test(id)) throw notFoundUpload();
    const up = await this.db.upload.findUnique({ where: { id } });
    if (!up || up.ownerId !== userId) throw notFoundUpload();
    return this.presentUpload(up);
  }

  /**
   * Accès à une photo importée : le propriétaire toujours ; les autres seulement si la pièce
   * figure dans une tenue qu'ils peuvent ouvrir (publique, ou compte privé dont ils sont abonnés acceptés).
   * Le dressing privé n'est jamais servi à un tiers.
   */
  async media(viewerId: string | undefined, id: string, reply: FastifyReply) {
    if (!UUID_RE.test(id)) throw notFoundUpload();
    const up = await this.db.upload.findUnique({ where: { id }, select: { ownerId: true, storageKey: true, status: true } });
    if (!up || up.status !== 'READY' || !up.storageKey.startsWith('u/')) throw notFoundUpload();
    // Une photo retirée par la modération ne sort plus, même par son adresse directe (S-02).
    if (await this.db.garment.count({ where: { imageUploadId: id, status: 'MODERATED' } })) throw notFoundUpload();
    if (up.ownerId !== viewerId) {
      const shown = await this.db.outfitItem.count({ where: { garment: { imageUploadId: id }, outfit: await this.access.outfitWhere(viewerId) } });
      if (!shown) throw notFoundUpload();
    }
    const file = join(UPLOAD_DIR, up.storageKey);
    try { statSync(file); } catch { throw notFoundUpload(); }
    return reply.header('content-type', 'image/webp').header('cache-control', 'private, max-age=3600').send(createReadStream(file));
  }

  // ---------------------------------------------------------------- dressing (privé par défaut)
  async wardrobe(userId: string) {
    const rows = await this.db.wardrobeItem.findMany({ where: { userId }, include: { garment: { include: garmentInclude } }, orderBy: { addedAt: 'desc' }, take: MAX_WARDROBE });
    return { data: rows.filter((r) => r.garment.status !== 'MODERATED').map((r) => ({ ...this.present.garment(r.garment), owned: r.owned, addedAt: r.addedAt.toISOString() })) };
  }

  async addToWardrobe(userId: string, body: any) {
    const v = new V(body);
    const uploadId = v.str('uploadId', { pattern: UUID_RE, optional: true });
    const garmentId = v.str('garmentId', { pattern: UUID_RE, optional: true });
    if (!uploadId && !garmentId) v.add('uploadId', 'REQUIRED');
    v.done();
    if ((await this.db.wardrobeItem.count({ where: { userId } })) >= MAX_WARDROBE) throw new Problem(422, 'WARDROBE_LIMIT', `${MAX_WARDROBE} pièces au maximum`);
    if (garmentId) {
      // Favori catalogue : « je n'ai pas la pièce » (owned = false).
      const g = await this.db.garment.findUnique({ where: { id: garmentId }, select: { source: true, status: true } });
      if (!g || g.source !== 'CATALOG' || g.status !== 'ACTIVE') throw notFoundGarment();
      await this.db.wardrobeItem.createMany({ data: [{ userId, garmentId, owned: body.owned === true }], skipDuplicates: true });
      return this.one(userId, garmentId);
    }
    const name = v.str('name', { min: 2, max: 80, trim: true });
    const category = v.str('category', { max: 40 });
    const colors: string[] = Array.isArray(body.colors) ? body.colors.filter((c: unknown) => typeof c === 'string' && /^[a-z-]{2,20}$/.test(c)).slice(0, 3) : [];
    if (body.acceptedContentLicense !== true) v.add('acceptedContentLicense', 'MUST_ACCEPT');
    v.done();
    const [up, cat] = await Promise.all([
      this.db.upload.findUnique({ where: { id: uploadId! } }),
      this.db.category.findUnique({ where: { slug: category! } }),
    ]);
    if (!up || up.ownerId !== userId) throw notFoundUpload();
    if (up.status !== 'READY') throw new Problem(409, 'UPLOAD_NOT_READY', 'Photo pas encore reçue');
    if (!cat) throw new Problem(400, 'VALIDATION_FAILED', 'Requête invalide', undefined, [{ field: 'category', code: 'UNKNOWN' }]);
    const g = await this.db.$transaction(async (tx) => {
      // Une photo, une pièce : deux envois simultanés de la même photo passent l'un après l'autre.
      await tx.$queryRaw`SELECT 1 AS ok FROM uploads WHERE id = ${up.id}::uuid FOR NO KEY UPDATE`;
      if (await tx.garment.findFirst({ where: { imageUploadId: up.id }, select: { id: true } })) throw new Problem(409, 'UPLOAD_ALREADY_USED', 'Photo déjà utilisée');
      return tx.garment.create({
        data: {
          source: 'USER_UPLOAD', ownerId: userId, categoryId: cat.id, name: name!, colorPrimary: colors[0] ?? 'unknown', colors,
          imageUploadId: up.id, licenseSource: 'USER_GRANT', licenseRef: `cgu:${new Date().toISOString().slice(0, 10)}`,
          wardrobe: { create: { userId, owned: true } },
        },
      });
    }, TX);
    return this.one(userId, g.id);
  }

  private async one(userId: string, garmentId: string) {
    const r = await this.db.wardrobeItem.findUnique({ where: { userId_garmentId: { userId, garmentId } }, include: { garment: { include: garmentInclude } } });
    if (!r) throw notFoundGarment();
    return { ...this.present.garment(r.garment), owned: r.owned, addedAt: r.addedAt.toISOString() };
  }

  async rename(userId: string, garmentId: string, body: any) {
    const v = new V(body);
    const name = v.str('name', { min: 2, max: 80, trim: true });
    v.done();
    const g = UUID_RE.test(garmentId) ? await this.db.garment.findUnique({ where: { id: garmentId } }) : null;
    if (!g || g.ownerId !== userId) throw notFoundGarment();
    await this.db.garment.update({ where: { id: garmentId }, data: { name: name! } });
    return this.one(userId, garmentId);
  }

  async remove(userId: string, garmentId: string) {
    if (!UUID_RE.test(garmentId)) throw notFoundGarment();
    const files = await retryOnConflict(() => this.db.$transaction(async (tx) => {
      // Même verrou que la publication : une tenue en cours avec cette pièce passe avant ou après, jamais pendant.
      await tx.$queryRaw`SELECT 1 AS ok FROM garments WHERE id = ${garmentId}::uuid FOR UPDATE`;
      await tx.wardrobeItem.deleteMany({ where: { userId, garmentId } });
      // Déjà publiée : reste dans les tenues (lignée intacte), retirée des recherches. Plus utilisée : photo effacée.
      await tx.garment.updateMany({ where: { id: garmentId, ownerId: userId, status: 'ACTIVE' }, data: { status: 'HIDDEN' } });
      return releaseImported(tx, (await tx.garment.findMany({ where: { id: garmentId, ownerId: userId }, select: { id: true } })).map((g) => g.id));
    }, TX));
    eraseFiles(files);
  }

  // ---------------------------------------------------------------- brouillons (Fit Builder)
  private parseDraft(body: any) {
    const v = new V(body);
    const parentOutfitId = v.str('parentOutfitId', { pattern: UUID_RE, optional: true });
    const inheritedGarmentId = v.str('inheritedGarmentId', { pattern: UUID_RE, optional: true });
    const p = body?.payload;
    if (!p || typeof p !== 'object' || Array.isArray(p) || !Number.isInteger(p.schemaVersion) || p.schemaVersion < 1) v.add('payload', 'SCHEMA_VERSION_REQUIRED');
    else if (JSON.stringify(p).length > 32_768) v.add('payload', 'TOO_LARGE');
    // jsonb refuse le caractère NUL.
    else if (/(?<!\\)(?:\\\\)*\\u0000/.test(JSON.stringify(p))) v.add('payload', 'INVALID_CHARACTER');
    v.done();
    return { parentOutfitId: parentOutfitId ?? null, payload: { ...p, inheritedGarmentId: inheritedGarmentId ?? p.inheritedGarmentId ?? null } };
  }

  private async presentDraft(d: { id: string; parentOutfitId: string | null; payload: any; updatedAt: Date }) {
    let parentAvailable = true;
    if (d.parentOutfitId) {
      const p = await this.db.outfit.findUnique({ where: { id: d.parentOutfitId }, select: { status: true, deletedAt: true, mutationPolicy: true } });
      parentAvailable = !!p && p.status === 'PUBLISHED' && !p.deletedAt && p.mutationPolicy !== 'CLOSED';
    }
    return { id: d.id, parentOutfitId: d.parentOutfitId, inheritedGarmentId: d.payload?.inheritedGarmentId ?? null, payload: d.payload, updatedAt: d.updatedAt.toISOString(), parentAvailable };
  }

  async drafts(userId: string) {
    const rows = await this.db.outfitDraft.findMany({ where: { userId }, orderBy: { updatedAt: 'desc' }, take: MAX_DRAFTS });
    return { data: await Promise.all(rows.map((d) => this.presentDraft(d))), page: { nextCursor: null, hasMore: false } };
  }

  private async ownDraft(userId: string, id: string) {
    const d = UUID_RE.test(id) ? await this.db.outfitDraft.findUnique({ where: { id } }) : null;
    if (!d || d.userId !== userId) throw new Problem(404, 'DRAFT_NOT_FOUND', 'Brouillon introuvable');
    return d;
  }

  async draft(userId: string, id: string) { return this.presentDraft(await this.ownDraft(userId, id)); }

  /** Tenue parente disparue (ou inventée) : 400 explicite plutôt qu'une erreur de clé étrangère. */
  private async checkParent(id: string | null) {
    if (id && !(await this.db.outfit.count({ where: { id } }))) throw badRequest([{ field: 'parentOutfitId', code: 'NOT_FOUND' }]);
  }

  async createDraft(userId: string, body: any) {
    const d = this.parseDraft(body);
    await this.checkParent(d.parentOutfitId);
    if ((await this.db.outfitDraft.count({ where: { userId } })) >= MAX_DRAFTS) throw new Problem(422, 'DRAFT_LIMIT', `${MAX_DRAFTS} brouillons au maximum`);
    return this.presentDraft(await this.db.outfitDraft.create({ data: { userId, parentOutfitId: d.parentOutfitId, payload: d.payload } }));
  }

  async putDraft(userId: string, id: string, body: any) {
    const d = this.parseDraft(body);
    await this.ownDraft(userId, id);
    await this.checkParent(d.parentOutfitId);
    return this.presentDraft(await this.db.outfitDraft.update({ where: { id }, data: { parentOutfitId: d.parentOutfitId, payload: d.payload } }));
  }

  async deleteDraft(userId: string, id: string) {
    await this.ownDraft(userId, id);
    await this.db.outfitDraft.delete({ where: { id } });
  }
}

@Controller()
export class WardrobeController {
  constructor(private readonly w: WardrobeService) {}

  @RateLimit('upload', 30, 10 * 60_000, 'user') @Post('uploads') @HttpCode(201) upload(@CurrentUser() u: AuthUser, @Body() b: any) { return this.w.createUpload(u.id, b); }
  @RateLimit('upload-content', 30, 10 * 60_000, 'user') @Put('uploads/:id/content') content(@CurrentUser() u: AuthUser, @Param('id') id: string, @Req() req: FastifyRequest) { return this.w.putContent(u.id, id, req.body, req.headers['content-type']); }
  @Post('uploads/:id/complete') complete(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.w.complete(u.id, id); }
  @Public() @ExpiredAsGuest() @Get('media/:id') media(@Param('id') id: string, @Res() res: FastifyReply, @CurrentUser() u?: AuthUser) { return this.w.media(u?.id, id, res); }

  @Get('me/wardrobe') wardrobe(@CurrentUser() u: AuthUser) { return this.w.wardrobe(u.id); }
  @Post('me/wardrobe') @HttpCode(201) add(@CurrentUser() u: AuthUser, @Body() b: any) { return this.w.addToWardrobe(u.id, b); }
  @Patch('me/wardrobe/:id') rename(@CurrentUser() u: AuthUser, @Param('id') id: string, @Body() b: any) { return this.w.rename(u.id, id, b); }
  @Delete('me/wardrobe/:id') @HttpCode(204) remove(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.w.remove(u.id, id); }
  /** Dressing d'un autre utilisateur : toujours privé (sprint 3). */
  @Public() @Get('users/:id/wardrobe') other(@Param('id') id: string, @CurrentUser() u?: AuthUser) {
    if (u?.id === id) return this.w.wardrobe(u.id);
    throw new Problem(403, 'WARDROBE_PRIVATE', 'Ce dressing est privé');
  }

  @Get('me/drafts') drafts(@CurrentUser() u: AuthUser) { return this.w.drafts(u.id); }
  @Post('me/drafts') @HttpCode(201) createDraft(@CurrentUser() u: AuthUser, @Body() b: any) { return this.w.createDraft(u.id, b); }
  @Get('me/drafts/:id') draft(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.w.draft(u.id, id); }
  @Put('me/drafts/:id') putDraft(@CurrentUser() u: AuthUser, @Param('id') id: string, @Body() b: any) { return this.w.putDraft(u.id, id, b); }
  @Delete('me/drafts/:id') @HttpCode(204) deleteDraft(@CurrentUser() u: AuthUser, @Param('id') id: string) { return this.w.deleteDraft(u.id, id); }
}
