import { Injectable } from '@nestjs/common';

/** Sérialisation vers les schémas du contrat (docs/api/openapi.yaml). Images : chemins relatifs
 *  à l'origine de l'API (`/static/...`), résolus par le client — pas encore de CDN (BUGS.md). */
@Injectable()
export class Present {
  static rank(level: number): string {
    if (level >= 40) return 'legend';
    if (level >= 30) return 'icon';
    if (level >= 20) return 'trendsetter';
    if (level >= 10) return 'stylist';
    if (level >= 5) return 'creator';
    return 'rookie';
  }

  user(u: { id: string; role?: string }, p: { handle: string; displayName: string | null; level: number }) {
    return {
      id: u.id, handle: p.handle, displayName: p.displayName ?? p.handle, avatar: null,
      rank: Present.rank(p.level), level: p.level, isOfficial: u.role === 'OFFICIAL',
    };
  }

  image(up: { id: string; storageKey: string; width: number | null; height: number | null } | null, dominant?: string) {
    if (!up) return null;
    // Photos importées (dressing) : servies par /v1/media/{id} avec contrôle d'accès, jamais en statique.
    const url = up.storageKey.startsWith('u/') ? `/v1/media/${up.id}` : `/static/${up.storageKey}`;
    return {
      id: up.id, width: up.width ?? 800, height: up.height ?? 800, hasAlpha: true,
      ...(dominant ? { dominantColor: dominant.toUpperCase() } : {}),
      variants: { thumb: url, medium: url, large: url },
    };
  }

  garment(g: any) {
    return {
      id: g.id, name: g.name, category: g.category.slug, family: g.category.family,
      isPrincipal: g.category.family !== 'ACCESSORY', brandName: g.brand?.name ?? null,
      image: this.image(g.image, g.colorPrimary?.startsWith('#') ? g.colorPrimary : undefined),
      colors: g.colors, fit: g.fit ?? null, isDemo: g.isDemo,
      universes: g.styleTags?.map((t: any) => t.styleTag.slug) ?? [],
      isWithdrawn: g.status === 'VISUAL_WITHDRAWN' || g.status === 'MODERATED',
      isPrivate: g.source === 'USER_UPLOAD',
    };
  }

  author(o: any) {
    return o.author && o.author.profile && o.status !== 'GHOST' ? this.user(o.author, o.author.profile) : null;
  }

  outfit(o: any, viewer?: { myMutationId: string | null; authenticated: boolean; liked?: boolean; saved?: boolean }) {
    const items = [...o.items].sort((a: any, b: any) => a.zIndex - b.zIndex);
    const inh = items.find((i: any) => i.inheritedFromItemId);
    const canMutate = !!viewer?.authenticated && o.status === 'PUBLISHED' && o.mutationPolicy === 'OPEN' && !viewer.myMutationId;
    return {
      id: o.id, status: o.status.toLowerCase(), visibility: o.visibility.toLowerCase(),
      author: this.author(o), caption: o.status === 'GHOST' ? null : o.caption,
      styleTags: o.styleTags?.map((t: any) => t.styleTag.slug) ?? [],
      cover: null,
      canvas: o.canvas ?? { schemaVersion: 1, aspectRatio: '9:16', background: { kind: 'solid', color: '#121212' } },
      items: items.map((i: any) => ({
        id: i.id, garment: this.garment(i.garment), role: i.isMain ? 'principal' : 'secondary',
        transform: { x: i.posX, y: i.posY, scale: i.scale, rotation: i.rotationDeg, z: i.zIndex },
        isInherited: !!i.inheritedFromItemId,
        survivalStreak: i.inheritedFromItemId ? i.survivalGenerations - 1 : 0,
      })),
      parentId: o.parentId, rootId: o.rootId, lineageCode: o.root?.lineage?.code ?? o.lineage?.code ?? null,
      generation: o.generation,
      inherited: inh ? {
        outfitItemId: inh.inheritedFromItemId, garment: this.garment(inh.garment),
        fromOutfitId: o.parentId, fromGeneration: o.generation - 1,
        fromAuthor: o.parent ? this.author(o.parent) : null,
      } : null,
      mutationsEnabled: o.mutationPolicy !== 'CLOSED',
      counters: { likes: o.likesCount, saves: o.savesCount, children: o.childrenCount, descendants: o.descendantsCount },
      viewer: {
        liked: !!viewer?.liked, saved: !!viewer?.saved, myMutationId: viewer?.myMutationId ?? null, canMutate,
        cannotMutateReason: canMutate ? null : !viewer?.authenticated ? 'not_authenticated'
          : viewer.myMutationId ? 'own_limit_reached' : o.status === 'GHOST' ? 'ghost' : 'disabled_by_author',
      },
      isDemo: o.isDemo,
      version: 1, createdAt: o.publishedAt.toISOString(), publishedAt: o.publishedAt.toISOString(),
    };
  }
}
