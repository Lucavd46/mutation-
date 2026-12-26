import type { Prisma } from '../generated/prisma/client';

/** Interblocage (40P01), conflit d'écriture (40001 / P2034) : la transaction a été annulée, on la rejoue. */
const isConflict = (e: unknown) =>
  /\b(40P01|40001|P2034)\b|deadlock/i.test(String((e as Error)?.message) + String((e as any)?.code ?? '') + JSON.stringify((e as any)?.meta ?? {}));

/** Les verrous ordonnés évitent les conflits ; ce filet couvre les cas restants, avec une attente aléatoire. */
export async function retryOnConflict<T>(run: () => Promise<T>, attempts = 4): Promise<T> {
  for (let i = 1; ; i++) {
    try { return await run(); } catch (e) {
      if (i >= attempts || !isConflict(e)) throw e;
      await new Promise((r) => setTimeout(r, 20 * i + Math.random() * 60 * i));
    }
  }
}

/** Attente d'une connexion puis durée maximale : une tenue populaire met les publications en file. */
export const TX = { maxWait: 10_000, timeout: 15_000 } as const;

/** File d'attente par compte, jusqu'à la fin de la transaction. */
export const lockProfile = (tx: Prisma.TransactionClient, userId: string) =>
  tx.$queryRaw`SELECT 1 AS ok FROM profiles WHERE user_id = ${userId}::uuid FOR NO KEY UPDATE`;
