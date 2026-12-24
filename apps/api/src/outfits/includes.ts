export const garmentInclude = {
  category: true,
  brand: true,
  image: true,
  styleTags: { include: { styleTag: true } },
} as const;

/** `status` sert au contrôle d'accès et n'est jamais renvoyé. Auteur : jamais l'e-mail, le hash ni la date de naissance (minimisation). */
export const authorInclude = { select: { id: true, role: true, status: true, profile: true } } as const;

export const outfitInclude = {
  author: authorInclude,
  parent: { select: { id: true, status: true, visibility: true, deletedAt: true, authorId: true, author: authorInclude } },
  root: { select: { lineage: { select: { code: true } } } },
  lineage: { select: { code: true } },
  styleTags: { include: { styleTag: true } },
  items: { include: { garment: { include: garmentInclude } } },
} as const;

/** Nœud d'arbre ou porteur d'une pièce (`OutfitsService.node`). */
export const nodeInclude = { author: authorInclude, items: { include: { garment: { include: garmentInclude } } } } as const;
