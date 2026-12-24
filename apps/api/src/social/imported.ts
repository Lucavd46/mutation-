import { Logger } from '@nestjs/common';
import { unlinkSync } from 'node:fs';
import { join } from 'node:path';
import { Prisma } from '../generated/prisma/client';

/** Stockage local des photos importées (remplacé par S3/R2 + URL présignées plus tard, ARCHITECTURE.md). */
export const UPLOAD_DIR = process.env.UPLOAD_DIR ?? join(__dirname, '..', '..', 'uploads');

/**
 * Efface les pièces importées retirées du dressing (HIDDEN) qu'aucune tenue encore affichée n'utilise.
 * Un nœud fantôme garde la référence à la pièce, sans son visuel. Une pièce modérée est conservée.
 * Renvoie les fichiers à effacer APRÈS le commit (`eraseFiles`).
 */
export async function releaseImported(tx: Prisma.TransactionClient, garmentIds: string[]): Promise<string[]> {
  const keys: string[] = [];
  const rows = await tx.garment.findMany({
    where: { id: { in: garmentIds }, source: 'USER_UPLOAD', status: 'HIDDEN' },
    select: { id: true, image: { select: { id: true, storageKey: true } }, outfitItems: { select: { outfit: { select: { status: true } } } } },
  });
  for (const g of rows) {
    if (g.outfitItems.some((i) => i.outfit.status !== 'GHOST')) continue;
    if (g.outfitItems.length) await tx.garment.update({ where: { id: g.id }, data: { status: 'VISUAL_WITHDRAWN', imageUploadId: null } });
    else await tx.garment.delete({ where: { id: g.id } });
    if (g.image?.storageKey.startsWith('u/')) {
      await tx.upload.delete({ where: { id: g.image.id } });
      keys.push(g.image.storageKey);
    }
  }
  return keys;
}

export function eraseFiles(keys: string[]) {
  for (const key of keys) {
    try { unlinkSync(join(UPLOAD_DIR, key)); } catch (e) {
      if ((e as NodeJS.ErrnoException).code !== 'ENOENT') new Logger('Uploads').error(`Fichier non effacé : ${key} (${(e as Error).message})`);
    }
  }
}
