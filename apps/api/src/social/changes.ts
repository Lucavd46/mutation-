import { Body, Controller, Get, HttpCode, Injectable, Post } from '@nestjs/common';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { badRequest } from '../common/problem';
import { UUID_RE } from '../common/validate';
import { AuthUser, CurrentUser } from '../auth/auth.guard';
import { authorInclude, garmentInclude } from '../outfits/includes';
import { OutfitsService } from '../outfits/outfits.service';
import { Access } from './access';
import { NotificationsService } from './notifications';

const MAX_PIECES = 5, MAX_BRANCHES = 6, MAX_STEPS = 60;

/**
 * « Depuis ta dernière visite » (D-070) : les alertes non lues de D-051, regroupées par pièce puis par branche.
 * Rien n'est créé ici. Tout est relu à chaque appel : une tenue supprimée, bloquée ou fermée n'apparaît plus.
 * Ce qui dépasse les limites reste non lu, donc affiché en alerte ordinaire puis à la visite suivante.
 */
@Injectable()
export class Changes {
  constructor(private readonly db: PrismaService, private readonly access: Access, private readonly outfits: OutfitsService,
    private readonly notes: NotificationsService, private readonly present: Present) {}

  async list(userId: string) {
    const [v, alerts] = await Promise.all([this.access.viewer(userId), this.notes.unseen(userId)]);
    const wanted = [...new Set(alerts.flatMap((a) => a.outfitIds))];
    if (!wanted.length) return { data: [] };
    const items = await this.db.outfitItem.findMany({
      where: { inheritedFromItemId: { not: null }, origin: { outfit: { authorId: userId } }, outfit: { AND: [{ id: { in: wanted }, authorId: { not: userId } }, this.access.whereFor(v)] } },
      select: {
        originItemId: true, origin: { select: { outfitId: true, garment: { include: garmentInclude } } },
        outfit: { select: { id: true, path: true, generation: true, publishedAt: true, author: authorInclude } },
      },
    });
    const pieces = new Map<string, typeof items>();
    for (const i of items) pieces.set(i.originItemId!, [...(pieces.get(i.originItemId!) ?? []), i]);
    const latest = (rows: typeof items) => Math.max(...rows.map((r) => r.outfit.publishedAt.getTime()));
    const cards = [...pieces].sort(([, a], [, b]) => latest(b) - latest(a)).slice(0, MAX_PIECES).map(([originItemId, rows]) => {
      const byId = new Map(rows.map((r) => [r.outfit.id, r.outfit]));
      const inner = new Set(rows.flatMap((r) => r.outfit.path.filter((id) => id !== r.outfit.id)));
      const placed = new Set<string>();
      let room = MAX_STEPS;
      // Une branche par bout encore inédit, la plus longue d'abord. Le tronc commun n'est montré qu'une fois.
      const branches = rows.map((r) => r.outfit).filter((o) => !inner.has(o.id))
        .sort((a, b) => b.generation - a.generation || a.publishedAt.getTime() - b.publishedAt.getTime() || a.id.localeCompare(b.id)).slice(0, MAX_BRANCHES)
        .flatMap((leaf) => {
          const steps = leaf.path.filter((id) => byId.has(id) && !placed.has(id)).map((id) => byId.get(id)!).slice(0, Math.max(0, room));
          if (!steps.length) return [];
          room -= steps.length;
          for (const s of steps) placed.add(s.id);
          const start = leaf.path.indexOf(rows[0].origin!.outfitId);
          return [{ steps, before: leaf.path.slice(start, leaf.path.indexOf(steps[0].id)).filter((id) => !byId.has(id)) }];
        });
      return { originItemId, garment: rows[0].origin!.garment, branches, placed };
    });
    const ends = cards.flatMap((c) => c.branches.map((b) => b.steps[b.steps.length - 1].id));
    const [open, next] = await Promise.all([
      this.db.outfit.findMany({ where: { AND: [{ id: { in: cards.flatMap((c) => c.branches.flatMap((b) => b.before)) } }, this.access.whereFor(v)] }, select: { id: true } }),
      this.db.outfit.findMany({ where: { parentId: { in: ends }, status: 'PUBLISHED', deletedAt: null }, select: {
        parentId: true, status: true, visibility: true, deletedAt: true, authorId: true, author: { select: { status: true } }, items: { where: { inheritedFromItemId: { not: null } }, select: { originItemId: true } },
      } }),
    ]);
    const visible = new Set(open.map((o) => o.id));
    const lastSeen = (before: string[]) => before.filter((id) => visible.has(id)).pop();
    const full = new Map((await this.outfits.byIds([...new Set([...ends, ...cards.flatMap((c) => c.branches.flatMap((b) => lastSeen(b.before) ?? []))])], userId)).map((o) => [o.id, o]));
    return {
      data: cards.map((c) => {
        const garment = this.present.garment(c.garment);
        return {
          originItemId: c.originItemId, garment: { name: garment.name, category: garment.category, image: garment.image }, count: c.placed.size,
          // Alertes entièrement racontées par cette carte : l'application n'affiche pas leur ligne en double.
          alertIds: alerts.filter((a) => a.outfitIds.length && a.outfitIds.every((id) => c.placed.has(id))).map((a) => a.id),
          branches: c.branches.flatMap((b) => {
            const end = b.steps[b.steps.length - 1], latest = full.get(end.id);
            if (!latest) return []; // cachée entre les deux lectures
            const kids = next.filter((k) => k.parentId === end.id), before = lastSeen(b.before);
            return [{
              lastSeen: (before && full.get(before)) ?? null, latest,
              // Dit seulement ce que le lecteur peut vérifier, et jamais si une tenue cachée porte encore la pièce.
              stopped: kids.some((k) => this.access.canSee(v, k)) && !kids.some((k) => k.items.some((i) => i.originItemId === c.originItemId)),
              steps: b.steps.map((s) => ({ outfitId: s.id, generation: s.generation, publishedAt: s.publishedAt.toISOString(), author: this.present.author(s) })),
            }];
          }),
        };
      }).filter((c) => c.branches.length),
    };
  }
}

@Controller('notifications')
export class ChangesController {
  constructor(private readonly changes: Changes, private readonly notes: NotificationsService) {}
  @Get('changes') list(@CurrentUser() u: AuthUser) { return this.changes.list(u.id); }
  @Post('seen') @HttpCode(204) seen(@CurrentUser() u: AuthUser, @Body() b: any) {
    const ids = b?.outfitIds;
    if (!Array.isArray(ids) || ids.length > 100 || !ids.every((i) => typeof i === 'string' && UUID_RE.test(i))) throw badRequest([{ field: 'outfitIds', code: 'TYPE' }]);
    return this.notes.markSeen(u.id, ids.map((i: string) => i.toLowerCase()));
  }
}
