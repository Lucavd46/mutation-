import { Injectable } from '@nestjs/common';
import { Prisma } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { Problem } from '../common/problem';
import { accountUnavailable } from '../auth/auth.guard';

type Tx = Prisma.TransactionClient;
const CAP = 400;
const threshold = (level: number) => Math.round(60 * Math.pow(level - 1, 1.8));
const awards = {
  FIRST_PUBLISH: [100, 1], PUBLISH_G0: [20, 3], PUBLISH_MUTATION: [30, 5],
  DAILY_DROP: [50, 1], MISSION: [40, 3],
} as const;

@Injectable()
export class Progress {
  constructor(private readonly db: PrismaService) {}

  /** Sérialise le budget journalier et les participations d'un même compte. */
  async lock(tx: Tx, userId: string) {
    const [profile] = await tx.$queryRaw<{ isPrivate: boolean; status: string }[]>`
      SELECT p.is_private AS "isPrivate", u.status::text FROM profiles p JOIN users u ON u.id = p.user_id
       WHERE p.user_id = ${userId}::uuid FOR UPDATE OF p`;
    if (!profile) throw new Problem(401, 'AUTH_REQUIRED', 'Compte introuvable');
    return profile;
  }

  /** Verrou d'écriture d'un compte actif : la suspension est relue dans la transaction. */
  async lockActive(tx: Tx, userId: string) {
    const profile = await this.lock(tx, userId);
    if (profile.status !== 'ACTIVE') throw accountUnavailable();
    return profile;
  }

  private async state(tx: Tx, userId: string) {
    const [clock] = await tx.$queryRaw<{ day: Date; expires: Date; now: Date }[]>`
      SELECT now() AS now, (now() AT TIME ZONE 'Europe/Paris')::date AS day,
        ((now() AT TIME ZONE 'Europe/Paris')::date + 3)::timestamp AT TIME ZONE 'Europe/Paris' AS expires`;
    const profile = await tx.profile.findUniqueOrThrow({ where: { userId } });
    const definition = await tx.missionDefinition.findUnique({ where: { code: 'premiere-creation' } });
    if (definition?.active) {
      await tx.userMission.createMany({
        data: [{ userId, missionId: definition.id, assignedFor: clock.day, expiresAt: clock.expires }], skipDuplicates: true,
      });
    }
    const missions = await tx.userMission.findMany({
      where: { userId, expiresAt: { gt: clock.now }, mission: { code: 'premiere-creation', active: true } },
      include: { mission: true }, orderBy: { assignedFor: 'asc' },
    });
    const events = await tx.xpEvent.groupBy({
      by: ['action'], where: { userId, day: clock.day }, _sum: { amount: true }, _count: true,
    });
    const latest = await tx.xpEvent.findFirst({ where: { userId }, orderBy: { day: 'desc' }, select: { day: true } });
    // Après trois jours civils complets sans création, les 300 prochains XP sont doublés.
    const bonus = latest && clock.day.getTime() - latest.day.getTime() >= 4 * 86400000 ? 300 : profile.returnBonusXp;
    return { ...clock, profile, missions, events, latest, bonus, today: events.reduce((n, e) => n + (e._sum.amount ?? 0), 0) };
  }

  async read(userId: string) {
    return this.db.$transaction(async tx => {
      await this.lock(tx, userId);
      const { profile, missions, bonus, today } = await this.state(tx, userId);
      const badges = await tx.userAchievement.findMany({ where: { userId }, include: { achievement: true }, orderBy: { achievement: { sortOrder: 'asc' } } });
      return {
        xp: profile.xpTotal, level: profile.level, rank: Present.rank(profile.level),
        xpForNextLevel: profile.level === 50 ? 0 : threshold(profile.level + 1),
        xpToday: today, xpDailyCap: CAP, returnBonusRemaining: bonus,
        missions: missions.map(m => ({
          id: m.id, slug: m.mission.code, label: m.mission.titleFr, progress: m.progress, target: m.target,
          xpReward: m.mission.xpReward, expiresAt: m.expiresAt.toISOString(), status: m.completedAt ? 'completed' : 'active',
        })),
        badges: badges.map(b => ({
          slug: b.achievement.code, label: b.achievement.nameFr, description: b.achievement.descriptionFr, earnedAt: b.unlockedAt.toISOString(),
        })),
      };
    });
  }

  /** Même transaction que la tenue. Aucun crédit ne peut être demandé par le client. */
  async publish(tx: Tx, userId: string, outfitId: string, mutation: boolean, hash: string, challengeId?: string) {
    // Référence stable, indépendante de la mise en page, de l'ordre et de la suppression de la tenue.
    const ref = [hash.slice(0, 8), hash.slice(8, 12), hash.slice(12, 16), hash.slice(16, 20), hash.slice(20, 32)].join('-');
    const seen = await tx.xpEvent.findFirst({
      where: { userId, action: { in: ['PUBLISH_G0', 'PUBLISH_MUTATION'] }, refId: ref }, select: { id: true },
    });
    if (seen) return;
    const { day, now, profile, missions, events, latest, bonus, today } = await this.state(tx, userId);
    let remaining = bonus;
    let gained = 0;
    const award = async (action: keyof typeof awards, refId: string) => {
      const [rawAmount, limit] = awards[action];
      const count = events.find(e => e.action === action)?._count ?? 0;
      const amount = count >= limit ? 0 : Math.min(CAP - today - gained, rawAmount + Math.min(remaining, rawAmount));
      const saved = await tx.xpEvent.createMany({ data: [{ userId, action, day, refId, amount, rawAmount }], skipDuplicates: true });
      if (saved.count) {
        gained += amount;
        remaining -= Math.max(0, amount - rawAmount);
      }
    };
    if (!latest) await award('FIRST_PUBLISH', userId);
    await award(mutation ? 'PUBLISH_MUTATION' : 'PUBLISH_G0', ref);
    if (challengeId) await award('DAILY_DROP', challengeId);
    // Une création valide la plus ancienne mission en banque encore disponible.
    const mission = missions.find(m => !m.completedAt);
    if (mission) {
      await tx.userMission.update({ where: { id: mission.id }, data: { completedAt: now, progress: mission.target } });
      await award('MISSION', mission.id);
    }
    const codes = ['premier-look'];
    if (mutation) codes.push('premiere-mutation');
    if (challengeId) codes.push('premier-drop');
    const badges = await tx.achievement.findMany({ where: { code: { in: codes } }, select: { id: true } });
    await tx.userAchievement.createMany({
      data: badges.map(b => ({ userId, achievementId: b.id, context: { outfitId } })), skipDuplicates: true,
    });
    const xpTotal = profile.xpTotal + gained;
    let level = profile.level;
    while (level < 50 && xpTotal >= threshold(level + 1)) level++;
    await tx.profile.update({
      where: { userId }, data: {
        xpTotal, level, returnBonusXp: remaining,
        creationDays: { increment: latest?.day.getTime() === day.getTime() ? 0 : 1 },
      },
    });
  }
}
