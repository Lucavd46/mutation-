export const garmentInclude = {
  category: true,
  brand: true,
  image: true,
  styleTags: { include: { styleTag: true } },
} as const;

/** Auteur : jamais l'e-mail, le hash ni la date de naissance (minimisation). */
export const authorInclude = { select: { id: true, role: true, profile: true } } as const;

export const outfitInclude = {
  author: authorInclude,
  parent: { select: { id: true, status: true, author: authorInclude } },
  root: { select: { lineage: { select: { code: true } } } },
  lineage: { select: { code: true } },
  styleTags: { include: { styleTag: true } },
  items: { include: { garment: { include: garmentInclude } } },
} as const;
