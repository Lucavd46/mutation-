import { CanActivate, ExecutionContext, Injectable, createParamDecorator, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { Problem } from '../common/problem';

export const IS_PUBLIC = 'isPublic';
/** Route accessible sans jeton ; si un jeton valide est présent, l'utilisateur est quand même résolu. */
export const Public = () => SetMetadata(IS_PUBLIC, true);

export interface AuthUser { id: string }

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly jwt: JwtService, private readonly reflector: Reflector) {}
  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC, [ctx.getHandler(), ctx.getClass()]);
    const req = ctx.switchToHttp().getRequest();
    const h: string | undefined = req.headers['authorization'];
    if (h?.startsWith('Bearer ')) {
      try {
        const payload = await this.jwt.verifyAsync<{ sub: string; typ: string }>(h.slice(7));
        if (payload.typ === 'access') req.user = { id: payload.sub } satisfies AuthUser;
      } catch {
        if (!isPublic) throw new Problem(401, 'TOKEN_EXPIRED', 'Session expirée');
      }
    }
    if (!isPublic && !req.user) throw new Problem(401, 'UNAUTHENTICATED', 'Connexion requise');
    return true;
  }
}

export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext): AuthUser | undefined =>
  ctx.switchToHttp().getRequest().user);
