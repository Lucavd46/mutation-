import { Body, Controller, Get, Header, HttpCode, Injectable, Param, Post, Query } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { AuthUser, CurrentUser, Public } from '../auth/auth.guard';
import { badRequest, Problem } from '../common/problem';
import { RateLimit } from '../common/rate-limit';
import { queryStr, UUID_RE, V } from '../common/validate';
import { Access, Viewer } from '../social/access';
import { nodeInclude } from './includes';
import { OutfitsService } from './outfits.service';

const MINUTE = 60_000;
const OPTIONS = 4;
/** En dessous, le jeu ne sort que les données de démonstration, étiquetées (proposition du sprint 4, idée 7). */
const REAL_LINEAGES = 20;
const QUIZ_GENERATION = 4;

const shuffle = <T>(list: T[]) => {
  for (let i = list.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [list[i], list[j]] = [list[j], list[i]]; }
  return list;
};

/** Retrouver une lignée par son code imprimé (D-058), et deviner l'origine d'une tenue (D-059). */
@Injectable()
export class Discovery {
  constructor(private readonly db: PrismaService, private readonly access: Access, private readonly outfits: OutfitsService) {}

  /** Même 404 pour un code inconnu et pour une lignée dont le lecteur ne peut ouvrir aucune tenue. */
  async byCode(raw: string, viewerId?: string) {
    const notFound = new Problem(404, 'LINEAGE_NOT_FOUND', 'Aucune lignée ouverte avec ce code');
    // Base32 de Crockford : O et 0, I, L et 1 se confondent à la lecture d'une affiche.
    const body = raw.trim().toUpperCase().replace(/^MT(?:[-\s]|(?=.{4}))/, '').replace(/[-\s]/g, '').replace(/O/g, '0').replace(/[IL]/g, '1');
    if (!/^[0-9A-HJKMNP-TV-Z]{4,8}$/.test(body)) throw notFound;
    const lineage = await this.db.lineage.findUnique({ where: { code: `MT-${body}` } });
    if (!lineage) throw notFound;
    const open = await this.db.outfit.findFirst({
      where: { AND: [{ rootId: lineage.rootOutfitId }, this.access.whereFor(await this.access.viewer(viewerId))] },
      select: { id: true }, orderBy: [{ generation: 'asc' }, { publishedAt: 'asc' }, { id: 'asc' }],
    });
    if (!open) throw notFound;
    return {
      lineageCode: lineage.code, rootOutfitId: lineage.rootOutfitId, outfitId: open.id,
      stats: {
        descendants: Math.max(lineage.nodeCount - 1, 0), maxGeneration: lineage.maxGeneration, distinctStylists: lineage.stylistCount,
        countries: lineage.countryCount, branches: lineage.leafCount, mutationsLast24h: lineage.mutations24h,
        computedAt: (lineage.statsComputedAt ?? lineage.createdAt).toISOString(),
      },
    };
  }

  /** Tenue publique d'un auteur que le lecteur peut voir. */
  private shown(alias: 'o' | 'r', v: Viewer) {
    const t = Prisma.raw(alias);
    return Prisma.sql`${t}.status = 'PUBLISHED' AND ${t}.deleted_at IS NULL AND ${t}.visibility = 'PUBLIC'
      AND NOT ${t}.author_id = ANY(${[...v.blocked]}::uuid[]) AND EXISTS (SELECT 1 FROM users u WHERE u.id = ${t}.author_id AND u.status = 'ACTIVE')`;
  }

  /** Une tenue lointaine et quatre racines, dont la sienne. Rien dans la réponse ne désigne la bonne. */
  async question(viewerId?: string, excludeRaw?: string) {
    const exclude = (queryStr('exclude', excludeRaw) ?? '').split(',').filter(Boolean);
    if (exclude.length > 50 || !exclude.every((id) => UUID_RE.test(id))) throw badRequest([{ field: 'exclude', code: 'UUID' }]);
    const none = new Problem(404, 'QUIZ_UNAVAILABLE', 'Pas encore assez de lignées pour jouer');
    const v = await this.access.viewer(viewerId);
    const [{ n }] = await this.db.$queryRaw<{ n: number }[]>`
      SELECT count(*)::int AS n FROM lineages l JOIN outfits r ON r.id = l.root_outfit_id
       WHERE l.max_generation >= ${QUIZ_GENERATION} AND NOT l.is_demo AND ${this.shown('r', v)}`;
    const demo = n < REAL_LINEAGES;
    const [asked] = await this.db.$queryRaw<{ id: string; root_id: string; garment_id: string | null }[]>`
      SELECT o.id, o.root_id, (SELECT i.garment_id FROM outfit_items i WHERE i.outfit_id = o.id AND i.inherited_from_item_id IS NOT NULL LIMIT 1) AS garment_id
        FROM outfits o JOIN outfits r ON r.id = o.root_id JOIN lineages l ON l.root_outfit_id = r.id
       WHERE o.generation >= ${QUIZ_GENERATION} AND l.is_demo = ${demo} AND o.is_demo = ${demo} AND ${this.shown('o', v)} AND ${this.shown('r', v)}
         AND NOT o.id = ANY(${exclude}::uuid[])
       ORDER BY random() LIMIT 1`;
    if (!asked) throw none;
    // Fausses pistes : des univers proches, et jamais la pièce héritée, sinon un vrai indice mènerait à une mauvaise réponse.
    const others = await this.db.$queryRaw<{ id: string }[]>`
      SELECT c.id FROM (
        SELECT r.id FROM outfits r JOIN lineages l ON l.root_outfit_id = r.id
         WHERE r.generation = 0 AND r.id <> ${asked.root_id}::uuid AND l.is_demo = ${demo} AND ${this.shown('r', v)}
           AND NOT EXISTS (SELECT 1 FROM outfit_items i WHERE i.outfit_id = r.id AND i.garment_id = ${asked.garment_id}::uuid)
         ORDER BY random() LIMIT 200) c
       ORDER BY (SELECT count(DISTINCT t.style_tag_id) FROM outfit_items i JOIN garment_style_tags t ON t.garment_id = i.garment_id
                  WHERE i.outfit_id = c.id AND t.style_tag_id IN (
                    SELECT t2.style_tag_id FROM outfit_items i2 JOIN garment_style_tags t2 ON t2.garment_id = i2.garment_id WHERE i2.outfit_id = ${asked.root_id}::uuid)) DESC, random()
       LIMIT ${OPTIONS - 1}`;
    if (others.length < OPTIONS - 1) throw none;
    const ids = shuffle([asked.root_id, ...others.map((o) => o.id)]);
    const rows = new Map((await this.db.outfit.findMany({ where: { id: { in: [asked.id, ...ids] } }, include: nodeInclude })).map((o) => [o.id, o]));
    // Compteurs, parent et identité des pièces retirés : ils trahiraient la bonne racine.
    const blank = (id: string) => {
      const n = this.outfits.node(rows.get(id), v);
      return { ...n, parentId: null, childrenCount: 0, descendantsCount: 0, pieces: n.pieces.map((p) => ({ ...p, originItemId: null })) };
    };
    return { outfit: blank(asked.id), options: ids.map(blank), isDemo: demo };
  }

  async answer(outfitId: string, rootOutfitId: string, viewerId?: string) {
    const o = await this.access.visibleOutfit(outfitId, viewerId);
    const lineage = await this.db.lineage.findUnique({ where: { rootOutfitId: o.rootId }, select: { code: true } });
    return { correct: o.rootId === rootOutfitId, rootOutfitId: o.rootId, lineageCode: lineage?.code ?? null };
  }
}

@Controller()
export class DiscoveryController {
  constructor(private readonly discovery: Discovery) {}

  // Limite par adresse : un million de codes possibles, on ne les énumère pas.
  @Public() @RateLimit('lineage-code', 30, MINUTE, 'ip') @Get('lineages/:code') @Header('cache-control', 'no-store')
  byCode(@Param('code') code: string, @CurrentUser() u?: AuthUser) {
    return this.discovery.byCode(code, u?.id);
  }

  @Public() @RateLimit('ancestor-quiz', 60, MINUTE, 'ip') @Get('ancestor-quiz') @Header('cache-control', 'no-store')
  question(@Query('exclude') exclude?: string, @CurrentUser() u?: AuthUser) {
    return this.discovery.question(u?.id, exclude);
  }

  @Public() @RateLimit('ancestor-quiz-answer', 60, MINUTE, 'ip') @Post('ancestor-quiz/answers') @HttpCode(200)
  answer(@Body() body: any, @CurrentUser() u?: AuthUser) {
    const v = new V(body);
    const outfitId = v.str('outfitId', { pattern: UUID_RE }), rootOutfitId = v.str('rootOutfitId', { pattern: UUID_RE });
    v.done();
    return this.discovery.answer(outfitId!.toLowerCase(), rootOutfitId!.toLowerCase(), u?.id);
  }
}
