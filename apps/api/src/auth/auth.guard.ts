import { CanActivate, ExecutionContext, Injectable, createParamDecorator, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { Problem } from '../common/problem';
import { PrismaService } from '../prisma.service';

export const IS_PUBLIC = 'isPublic';
/** Route accessible sans jeton. Si un jeton est présent, il doit être valide : sinon 401 `TOKEN_EXPIRED`,
 *  pour que l'app rafraîchisse sa session au lieu d'être servie comme invitée. */
export const Public = () => SetMetadata(IS_PUBLIC, true);

const IGNORES_TOKEN = 'ignoresToken';
/** Routes d'authentification et de santé : l'app peut y joindre un vieux jeton, il est ignoré. */
export const IgnoresToken = () => SetMetadata(IGNORES_TOKEN, true);

const EXPIRED_AS_GUEST = 'expiredAsGuest';
/** Photos : l'image d'une tenue publique reste lisible avec un jeton expiré (le chargeur d'images de l'app
 *  ne passe pas par le rafraîchissement de session). Une photo privée répond 404 comme pour un invité. */
export const ExpiredAsGuest = () => SetMetadata(EXPIRED_AS_GUEST, true);

export interface AuthUser { id: string }

export const accountUnavailable = () => new Problem(403, 'ACCOUNT_SUSPENDED', 'Compte indisponible');

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly jwt: JwtService, private readonly reflector: Reflector, private readonly db: PrismaService) {}
  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const flag = (key: string) => this.reflector.getAllAndOverride<boolean>(key, [ctx.getHandler(), ctx.getClass()]);
    if (flag(IGNORES_TOKEN)) return true;
    const req = ctx.switchToHttp().getRequest();
    const token = /^Bearer(?:\s+(.*))?$/i.exec(req.headers['authorization'] ?? '');
    if (token) {
      const payload = await this.jwt.verifyAsync<{ sub: string; typ: string }>(token[1] ?? '').catch(() => null);
      if (payload?.typ !== 'access' && flag(EXPIRED_AS_GUEST)) return true;
      if (payload?.typ !== 'access') throw new Problem(401, 'TOKEN_EXPIRED', 'Session expirée');
      // Le jeton vit 15 min : une suspension ou une suppression doit agir tout de suite.
      const u = await this.db.user.findUnique({ where: { id: payload.sub }, select: { status: true } });
      if (!u) throw new Problem(401, 'AUTH_REQUIRED', 'Compte introuvable');
      // Suppression demandée : déconnecté partout sans attendre la fin du jeton.
      if (u.status === 'PENDING_DELETION') {
        if (flag(EXPIRED_AS_GUEST)) return true;
        throw new Problem(401, 'TOKEN_EXPIRED', 'Session expirée');
      }
      if (u.status !== 'ACTIVE' && req.method !== 'GET' && req.method !== 'HEAD') throw accountUnavailable();
      req.user = { id: payload.sub } satisfies AuthUser;
    }
    if (!flag(IS_PUBLIC) && !req.user) throw new Problem(401, 'AUTH_REQUIRED', 'Connexion requise');
    return true;
  }
}

export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext): AuthUser | undefined =>
  ctx.switchToHttp().getRequest().user);
