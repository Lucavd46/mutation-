import { Body, Controller, Get, HttpCode, Post, Req } from '@nestjs/common';
import type { FastifyRequest } from 'fastify';
import { AuthService } from './auth.service';
import { CurrentUser, Public, AuthUser } from './auth.guard';
import { HANDLE_RE, V } from '../common/validate';

const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

@Controller()
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public() @Post('auth/register') @HttpCode(201)
  register(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const email = v.str('email', { max: 254, pattern: EMAIL_RE })!;
    const password = v.str('password', { min: 10, max: 128 })!;
    const handle = v.str('handle', { min: 3, max: 24, pattern: HANDLE_RE })!;
    const birthDate = v.str('birthDate', { pattern: /^\d{4}-\d{2}-\d{2}$/ })!;
    const acceptedTermsVersion = v.str('acceptedTermsVersion', { max: 20 })!;
    const locale = v.str('locale', { optional: true, pattern: /^(fr|en)$/ });
    const displayName = v.str('displayName', { optional: true, max: 40 });
    const universes = Array.isArray(body?.universes) ? body.universes.filter((u: unknown) => typeof u === 'string').slice(0, 3) : undefined;
    v.done();
    return this.auth.register({ email, password, handle, birthDate, acceptedTermsVersion, locale, universes, displayName }, req.headers['user-agent']);
  }

  @Public() @Post('auth/login') @HttpCode(200)
  login(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const email = v.str('email', { max: 254 })!;
    const password = v.str('password', { max: 128 })!;
    v.done();
    return this.auth.login(email, password, req.headers['user-agent']);
  }

  @Public() @Post('auth/refresh') @HttpCode(200)
  async refresh(@Body() body: any, @Req() req: FastifyRequest) {
    const v = new V(body);
    const rt = v.str('refreshToken', { max: 200 })!;
    v.done();
    const s = await this.auth.refresh(rt, req.headers['user-agent']);
    return s.tokens;
  }

  @Public() @Post('auth/logout') @HttpCode(204)
  async logout(@Body() body: any) {
    if (typeof body?.refreshToken === 'string') await this.auth.logout(body.refreshToken);
  }

  @Get('me')
  me(@CurrentUser() user: AuthUser) {
    return this.auth.me(user.id);
  }
}
