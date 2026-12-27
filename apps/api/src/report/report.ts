import { Prisma } from '../generated/prisma/client';
import type { PrismaService } from '../prisma.service';

/** Rapport privé (D-071). Lecture seule, aucune collecte : seulement des lignes déjà écrites par le jeu. Aucun identifiant n'en sort. */
export interface Options { from: Date; to: Date; testDomains: string[] }
export const TZ = 'Europe/Paris';
const HOURS_72 = '72 hours'; // durée écoulée : le changement d'heure n'y change rien

const ratio = (part: number, all: number) => (all ? part / all : null);

export async function buildReport(db: PrismaService, o: Options) {
  return db.$transaction(async (tx) => {
    await tx.$executeRaw`SET TRANSACTION READ ONLY`;
    /** Comptes du calcul produit : ni officiels, ni équipe, ni démonstration, ni essais. */
    const people = Prisma.sql`people AS (SELECT id, created_at FROM users
      WHERE role = 'USER' AND NOT is_demo AND NOT split_part(lower(email), '@', 2) = ANY(${o.testDomains}::text[]))`;
    /** Reprises : une vraie personne mute la tenue d'une autre. `same` : la sienne. */
    const reuse = Prisma.sql`reuse AS (
      SELECT c.id, c.author_id AS by_id, c.published_at AS at, p.id AS parent_id, p.author_id AS of_id, c.author_id = p.author_id AS same,
             EXISTS (SELECT 1 FROM people x WHERE x.id = p.author_id) AS real_parent, EXISTS (SELECT 1 FROM challenges d WHERE d.root_outfit_id = p.id AND NOT d.is_demo) AS drop_root
        FROM outfits c JOIN people u ON u.id = c.author_id JOIN outfits p ON p.id = c.parent_id
       WHERE c.status = 'PUBLISHED' AND NOT c.is_demo AND NOT p.is_demo AND p.status = 'PUBLISHED' AND c.published_at <= ${o.to})`;
    const inPeriod = (col: Prisma.Sql) => Prisma.sql`${col} >= ${o.from} AND ${col} <= ${o.to}`;

    const weekly = await tx.$queryRaw<{ week: string; reusedAuthors: number; ownReuseAuthors: number }[]>`
      WITH ${people}, ${reuse}
      SELECT to_char(date_trunc('week', at AT TIME ZONE ${TZ}), 'YYYY-MM-DD') AS week,
             count(DISTINCT of_id) FILTER (WHERE NOT same)::int AS "reusedAuthors", count(DISTINCT of_id) FILTER (WHERE same)::int AS "ownReuseAuthors"
        FROM reuse WHERE real_parent AND ${inPeriod(Prisma.sql`at`)} GROUP BY 1 ORDER BY 1`;

    const [c] = await tx.$queryRaw<{ eligible: number; mutated: number; uncertain: number; immature: number; notOpen: number }[]>`
      WITH ${people}, ${reuse}, mine AS (
        SELECT o.id, o.published_at, o.visibility = 'PUBLIC' AND o.mutation_policy = 'OPEN' AS open, o.published_at + interval '${Prisma.raw(HOURS_72)}' <= ${o.to} AS mature
          FROM outfits o JOIN people u ON u.id = o.author_id
         WHERE o.status = 'PUBLISHED' AND NOT o.is_demo AND ${inPeriod(Prisma.sql`o.published_at`)}
      ), s AS (
        SELECT m.*, EXISTS (SELECT 1 FROM reuse r WHERE r.parent_id = m.id AND NOT r.same AND r.at <= m.published_at + interval '${Prisma.raw(HOURS_72)}') AS ok,
               EXISTS (SELECT 1 FROM outfits g WHERE g.parent_id = m.id AND g.status = 'GHOST' AND g.published_at <= m.published_at + interval '${Prisma.raw(HOURS_72)}') AS ghost
          FROM mine m)
      SELECT count(*) FILTER (WHERE open AND mature)::int AS eligible, count(*) FILTER (WHERE open AND mature AND ok)::int AS mutated,
             count(*) FILTER (WHERE open AND mature AND NOT ok AND ghost)::int AS uncertain, count(*) FILTER (WHERE open AND NOT mature)::int AS immature,
             count(*) FILTER (WHERE NOT open)::int AS "notOpen" FROM s`;
    const [gone] = await tx.$queryRaw<{ kept: number; erased: number }[]>`
      WITH ${people}
      SELECT (SELECT count(*)::int FROM outfits WHERE status = 'GHOST' AND NOT is_demo AND ${inPeriod(Prisma.sql`published_at`)}) AS kept,
             (SELECT coalesce(sum(greatest(0, e - n)), 0)::int FROM (
                SELECT (SELECT count(*) FROM xp_events x WHERE x.user_id = u.id AND x.action IN ('PUBLISH_G0', 'PUBLISH_MUTATION') AND ${inPeriod(Prisma.sql`x.created_at`)}) AS e,
                       (SELECT count(*) FROM outfits o WHERE o.author_id = u.id AND ${inPeriod(Prisma.sql`o.published_at`)}) AS n FROM people u) z) AS erased`;

    const [p] = await tx.$queryRaw<{ total: number; drop: number; follow: number }[]>`
      WITH ${people}, ${reuse}, w AS (
        SELECT EXISTS (SELECT 1 FROM challenge_entries e WHERE e.outfit_id = r.id) AS in_drop,
               EXISTS (SELECT 1 FROM follows f WHERE f.status = 'ACCEPTED' AND f.created_at <= ${o.to} AND ((f.follower_id, f.followee_id) = (r.by_id, r.of_id) OR (f.follower_id, f.followee_id) = (r.of_id, r.by_id))) AS linked
          FROM reuse r WHERE NOT r.same AND (r.real_parent OR r.drop_root) AND ${inPeriod(Prisma.sql`r.at`)})
      SELECT count(*)::int AS total, count(*) FILTER (WHERE in_drop)::int AS drop, count(*) FILTER (WHERE NOT in_drop AND linked)::int AS follow FROM w`;

    const [f] = await tx.$queryRaw<{ signups: number; published: number }[]>`
      WITH ${people} SELECT count(*)::int AS signups, count(*) FILTER (WHERE EXISTS (SELECT 1 FROM outfits o WHERE o.author_id = u.id AND o.published_at <= ${o.to}))::int AS published
        FROM people u WHERE ${inPeriod(Prisma.sql`u.created_at`)}`;
    /** Retour actif : une action volontaire datée, le N-ième jour calendaire de Paris après l'inscription. */
    const back = async (days: number) => {
      const [r] = await tx.$queryRaw<{ mature: number; returned: number; immature: number }[]>`
        WITH ${people}, acts AS (
          SELECT author_id AS who, published_at AS at FROM outfits WHERE author_id IS NOT NULL
          UNION ALL SELECT user_id, created_at FROM likes UNION ALL SELECT user_id, created_at FROM saves UNION ALL SELECT author_id, created_at FROM critiques
          UNION ALL SELECT follower_id, created_at FROM follows UNION ALL SELECT user_id, created_at FROM outfit_drafts UNION ALL SELECT user_id, added_at FROM wardrobe_items
        ), cohort AS (SELECT id, (created_at AT TIME ZONE ${TZ})::date + ${days}::int AS due FROM people WHERE ${inPeriod(Prisma.sql`created_at`)})
        SELECT count(*) FILTER (WHERE m)::int AS mature, count(*) FILTER (WHERE m AND ok)::int AS returned, count(*) FILTER (WHERE NOT m)::int AS immature
          FROM (SELECT due < (${o.to}::timestamptz AT TIME ZONE ${TZ})::date AS m, EXISTS (SELECT 1 FROM acts a WHERE a.who = c.id AND (a.at AT TIME ZONE ${TZ})::date = c.due) AS ok FROM cohort c) z`;
      return { ...r, rate: ratio(r.returned, r.mature) };
    };
    const [d] = await tx.$queryRaw<{ closed: number; median: number | null }[]>`
      SELECT count(*)::int AS closed, percentile_cont(0.5) WITHIN GROUP (ORDER BY depth)::float8 AS median FROM (
        SELECT coalesce((SELECT max(o.generation) - r.generation FROM challenge_entries e JOIN outfits o ON o.id = e.outfit_id WHERE e.challenge_id = d.id), 0) AS depth
          FROM challenges d JOIN outfits r ON r.id = d.root_outfit_id
         WHERE NOT d.is_demo AND d.status <> 'CANCELLED' AND ${inPeriod(Prisma.sql`d.ends_at`)}) z`;

    return {
      from: o.from.toISOString(), to: o.to.toISOString(), timezone: TZ, weekly,
      cohort72h: { ...c, rate: ratio(c.mutated, c.eligible), withdrawnKept: gone.kept, erasedAtLeast: gone.erased },
      paths: { total: p.total, drop: p.drop, followRecorded: p.follow, undetermined: p.total - p.drop - p.follow, invitations: null },
      funnel: { signups: f.signups, opened: null, pieceChosen: null, studioOpened: null, published: f.published },
      return7: await back(7), return30: await back(30),
      drops: { closed: d.closed, medianDepth: d.median },
    };
  }, { isolationLevel: 'RepeatableRead', timeout: 60_000 });
}
export type Report = Awaited<ReturnType<typeof buildReport>>;

const pct = (n: number, d: number) => (d ? `${n}/${d}, soit ${(Math.round((n / d) * 1000) / 10).toString().replace('.', ',')} %` : 'non mesurable (aucun cas observé)');
const day = (iso: string) => new Intl.DateTimeFormat('fr-FR', { timeZone: TZ, dateStyle: 'short', timeStyle: 'short' }).format(new Date(iso));

/** Sous ce nombre de tenues observées, aucun taux ne sert à décider. Hypothèse de lecture. */
const USABLE = 30;

export function toMarkdown(r: Report) {
  const c = r.cohort72h, p = r.paths;
  const advice = c.eligible < USABLE ? `Échantillon trop petit pour décider (moins de ${USABLE} tenues observées).`
    : c.rate! < 0.1 ? 'Sous 10 % : proposer d\'abord une expérience sur la première mutation, avant toute nouvelle fonction.' : 'Au-dessus de 10 % : pas d\'alerte.';
  return `# Rapport privé MUTATION

Du ${day(r.from)} au ${day(r.to)}, heure de Paris. Comptes officiels, d'équipe, de démonstration et d'essai exclus. Les cibles sont des hypothèses.

## 1. Auteurs repris par un autre compte, par semaine

| Semaine du | Auteurs repris par un autre compte | Auteurs qui se sont repris eux-mêmes |
|---|---|---|
${r.weekly.map((w) => `| ${w.week} | ${w.reusedAuthors} | ${w.ownReuseAuthors} |`).join('\n') || '| aucune reprise | | |'}

## 2. Tenues mutées par un autre compte en 72 h

**${pct(c.mutated, c.eligible)}** (cible : 30 %). ${advice}

- Trop récentes, pas encore comptées : ${c.immature}.
- Fermées ou réservées aux abonnés, donc hors calcul : ${c.notOpen}. C'est leur réglage au moment du rapport.
- Retirées mais gardées dans l'arbre : ${c.withdrawnKept}. Hors calcul. Elles avaient toutes une suite : les compter ferait monter le taux.
- Effacées sans trace : au moins ${c.erasedAtLeast}. Hors calcul. Elles n'avaient pas de suite : les compter ferait baisser le taux.
- Sans autre reprise que celle d'une tenue retirée depuis : ${c.uncertain}. Comptées comme non reprises, faute de savoir par qui.

## 3. D'où viennent les reprises

- Drop : ${pct(p.drop, p.total)}.
- Abonnement enregistré entre les deux comptes : ${pct(p.followRecorded, p.total)}. Cela ne prouve pas qu'il a servi.
- Indéterminé : ${pct(p.undetermined, p.total)}. Sans abonnement enregistré, on ne peut pas dire que les deux personnes ne se connaissent pas.
- Invitations : **inconnu**. Il faudrait un code d'invitation porté par l'inscription.

## 4. Parcours et retours

- Inscriptions : ${r.funnel.signups}. Au moins une tenue encore en ligne : ${pct(r.funnel.published, r.funnel.signups)}.
- Ouverture, choix de la pièce, entrée dans le studio : **inconnu**. Il faudrait trois événements datés, donc un accord.
- Retour actif à J7 : ${pct(r.return7.returned, r.return7.mature)} (cible : 30 %), ${r.return7.immature} trop récente(s).
- Retour actif à J30 : ${pct(r.return30.returned, r.return30.mature)} (cible : 15 %), ${r.return30.immature} trop récente(s).
- « Retour actif » : une action volontaire datée le 7e ou le 30e jour calendaire après l'inscription (tenue, brouillon, j'aime, favori, réaction, abonnement, pièce ajoutée au dressing). Une alerte envoyée par le serveur ne compte pas. Ouvrir l'application sans rien faire est inconnu : ce nombre est un minimum.
- Profondeur médiane des Drops clos, racine G0 : ${r.drops.medianDepth === null ? 'non mesurable (aucun Drop clos)' : `${r.drops.medianDepth.toString().replace('.', ',')} sur ${r.drops.closed} Drop(s)`} (cible : 6).
`;
}
