import { Body, Controller, Get, HttpCode, Post, Req, Res } from '@nestjs/common';
import type { FastifyReply, FastifyRequest } from 'fastify';
import { AuthService } from './auth.service';
import { CurrentUser, IgnoresToken, Public, AuthUser } from './auth.guard';
import { HANDLE_RE, SLUG_RE, V } from '../common/validate';
import { CONFIRMATION_REQUIRED, SignupService } from './signup';
import { RateLimit } from '../common/rate-limit';

const MIN = 60_000;

const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

@Controller()
export class AuthController {
  constructor(private readonly auth: AuthService, private readonly signup: SignupService) {}

  @Public() @IgnoresToken() @RateLimit('register', 30, 60 * MIN, 'ip') @Post('auth/register') @HttpCode(201)
  async register(@Body() body: any, @Req() req: FastifyRequest, @Res({ passthrough: true }) reply: FastifyReply) {
    const v = new V(body);
    const email = v.str('email', { max: 254, pattern: EMAIL_RE })!;
    const password = v.str('password', { min: 10, max: 128 })!;
    const handle = v.str('handle', { min: 3, max: 24, pattern: HANDLE_RE })!;
    const birthDate = v.str('birthDate', { pattern: /^\d{4}-\d{2}-\d{2}$/ })!;
    const acceptedTermsVersion = v.str('acceptedTermsVersion', { max: 20 })!;
    const locale = v.str('locale', { optional: true, pattern: /^(fr|en)$/ });
    const displayName = v.str('displayName', { optional: true, max: 40, trim: true }) || undefined;
    const universes = Array.isArray(body?.universes) ? body.universes.filter((u: unknown) => typeof u === 'string' && SLUG_RE.test(u)).slice(0, 3) : undefined;
    v.done();
    const input = { email, password, handle, birthDate, acceptedTermsVersion, locale, universes, displayName };
    if (!this.signup.enabled) return this.auth.register(input, req.headers['user-agent']);
    await this.signup.request(await this.auth.prepare(input, false), password);
    reply.status(202);
    return CONFIRMATION_REQUIRED;
  }

  @Public() @IgnoresToken() @RateLimit('login', 30, MIN, 'ip') @Post('auth/login') @HttpCode(200)
  login(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    const password = v.str('password', { max: 128 })!;
    if (body?.cancelDeletion !== undefined && typeof body.cancelDeletion !== 'boolean') v.add('cancelDeletion', 'TYPE');
    v.done();
    return this.auth.login(email, password, req.headers['user-agent'], req.ip, body.cancelDeletion === true);
  }

  @Public() @IgnoresToken() @RateLimit('refresh', 60, MIN, 'ip') @Post('auth/refresh') @HttpCode(200)
  async refresh(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const rt = v.str('refreshToken', { max: 200 })!;
    v.done();
    const s = await this.auth.refresh(rt, req.headers['user-agent']);
    return s.tokens;
  }

  @Public() @IgnoresToken() @Post('auth/logout') @HttpCode(204)
  async logout(@Body() body: any) {
    if (typeof body?.refreshToken === 'string') await this.auth.logout(body.refreshToken);
  }

  @Get('me')
  me(@CurrentUser() user: AuthUser) {
    return this.auth.me(user.id);
  }
}
