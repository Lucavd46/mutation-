import { Controller, Get, Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth/auth.controller';
import { AuthGuard, IgnoresToken, Public } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { CatalogController } from './catalog/catalog.controller';
import { Present } from './common/present';
import { ProblemFilter } from './common/problem';
import { RateLimiter, RateLimitGuard } from './common/rate-limit';
import { OutfitsController } from './outfits/outfits.controller';
import { OutfitsService } from './outfits/outfits.service';
import { DailyDrops } from './outfits/daily-drops';
import { Pieces, PiecesController } from './outfits/pieces';
import { Progress } from './outfits/progress';
import { PrismaService } from './prisma.service';
import { Access } from './social/access';
import { NotificationsController, NotificationsService } from './social/notifications';
import { SettingsController, SettingsService } from './social/settings';
import { SocialController, SocialService } from './social/social';
import { WardrobeController, WardrobeService } from './social/wardrobe';

@Controller()
class HealthController {
  constructor(private readonly db: PrismaService) {}
  @Public() @IgnoresToken() @Get('health')
  async health() {
    await this.db.$queryRaw`SELECT 1`;
    return { status: 'ok', db: 'ok', version: '0.6.0' };
  }
}

function jwtSecret(): string {
  const s = process.env.JWT_SECRET;
  if (s && s.length >= 32) return s;
  if (!['development', 'test', undefined].includes(process.env.NODE_ENV)) throw new Error('JWT_SECRET (≥ 32 caractères) obligatoire hors développement');
  console.warn('[MUTATION] JWT_SECRET absent : secret de DÉVELOPPEMENT utilisé, jetons non sûrs.');
  return 'dev-only-secret-not-for-production-0000';
}

@Module({
  imports: [JwtModule.register({ secret: jwtSecret(), signOptions: { algorithm: 'HS256', issuer: 'mutation-api' }, verifyOptions: { issuer: 'mutation-api' } })],
  controllers: [HealthController, AuthController, CatalogController, OutfitsController, SocialController, NotificationsController, WardrobeController, PiecesController, SettingsController],
  providers: [
    PrismaService, Present, AuthService, OutfitsService, DailyDrops, Progress, Access, NotificationsService, SocialService, WardrobeService, Pieces, SettingsService, RateLimiter,
    { provide: APP_GUARD, useClass: AuthGuard },
    { provide: APP_GUARD, useClass: RateLimitGuard },
    { provide: APP_FILTER, useClass: ProblemFilter },
  ],
})
export class AppModule {}
