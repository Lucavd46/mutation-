import { Body, Controller, Get, Injectable, Patch } from '@nestjs/common';
import { NotificationType } from '../generated/prisma/client';
import { PrismaService } from '../prisma.service';
import { AuthUser, CurrentUser } from '../auth/auth.guard';
import { badRequest, FieldError } from '../common/problem';

/** Types d'alertes réellement émis et désactivables (contrat `Settings.notifications`). */
const TYPES = {
  outfitMutated: 'OUTFIT_MUTATED', pieceSurvival: 'PIECE_SURVIVAL', newFollower: 'NEW_FOLLOWER', likes: 'LIKES_GROUPED',
} as const satisfies Record<string, NotificationType>;
const isObject = (x: unknown): x is Record<string, unknown> => typeof x === 'object' && x !== null && !Array.isArray(x);

@Injectable()
export class SettingsService {
  constructor(private readonly db: PrismaService) {}

  async read(userId: string) {
    const [profile, prefs] = await Promise.all([
      this.db.profile.findUniqueOrThrow({ where: { userId }, select: { locale: true, isPrivate: true } }),
      this.db.notificationPreference.findMany({ where: { userId } }),
    ]);
    const off = new Set(prefs.filter((p) => !p.inApp).map((p) => p.type));
    return {
      locale: profile.locale,
      notifications: Object.fromEntries(Object.entries(TYPES).map(([k, t]) => [k, !off.has(t)])),
      privacy: { privateAccount: profile.isPrivate },
    };
  }

  /** Fusion partielle. Un réglage prévu au contrat mais pas encore appliqué est refusé, jamais ignoré en silence. */
  async update(userId: string, body: unknown) {
    const errors: FieldError[] = [];
    if (!isObject(body)) throw badRequest([{ field: '', code: 'BODY_REQUIRED' }]);
    for (const k of Object.keys(body)) if (k !== 'notifications') errors.push({ field: k, code: 'NOT_SUPPORTED' });
    const wanted = body.notifications ?? {};
    if (!isObject(wanted)) throw badRequest([{ field: 'notifications', code: 'TYPE' }]);
    const changes: { type: NotificationType; inApp: boolean }[] = [];
    for (const [k, v] of Object.entries(wanted)) {
      if (!Object.hasOwn(TYPES, k)) errors.push({ field: `notifications.${k}`, code: 'NOT_SUPPORTED' });
      else if (typeof v !== 'boolean') errors.push({ field: `notifications.${k}`, code: 'TYPE' });
      else changes.push({ type: TYPES[k as keyof typeof TYPES], inApp: v });
    }
    if (errors.length) throw badRequest(errors);
    await this.db.$transaction(changes.map(({ type, inApp }) => this.db.notificationPreference.upsert({
      where: { userId_type: { userId, type } }, create: { userId, type, inApp }, update: { inApp },
    })));
    return this.read(userId);
  }
}

@Controller('me/settings')
export class SettingsController {
  constructor(private readonly s: SettingsService) {}
  @Get() read(@CurrentUser() u: AuthUser) { return this.s.read(u.id); }
  @Patch() update(@CurrentUser() u: AuthUser, @Body() b: unknown) { return this.s.update(u.id, b); }
}
