import { Controller, Get, Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth/auth.controller';
import { AuthGuard, IgnoresToken, Public } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { AccountController, AccountPurge, AccountService } from './auth/account';
import { SignupController, SignupService } from './auth/signup';
import { Mailer } from './auth/mailer';
import { jwtSecret } from './auth/secret';
import { CatalogController } from './catalog/catalog.controller';
import { Present } from './common/present';
import { ProblemFilter } from './common/problem';
import { RateLimiter, RateLimitGuard } from './common/rate-limit';
import { OutfitsController } from './outfits/outfits.controller';
import { OutfitsService } from './outfits/outfits.service';
import { DailyDrops } from './outfits/daily-drops';
import { Pieces, PiecesController } from './outfits/pieces';
import { Discovery, DiscoveryController } from './outfits/discovery';
import { Progress } from './outfits/progress';
import { PrismaService } from './prisma.service';
import { Access } from './social/access';
import { Changes, ChangesController } from './social/changes';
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
    return { status: 'ok', db: 'ok', version: '0.9.0-beta.1' };
  }
}

if (!process.env.JWT_SECRET) console.warn('[MUTATION] JWT_SECRET absent : secret de DÉVELOPPEMENT utilisé, jetons non sûrs.');

@Module({
  imports: [JwtModule.register({ secret: jwtSecret(), signOptions: { algorithm: 'HS256', issuer: 'mutation-api' }, verifyOptions: { issuer: 'mutation-api' } })],
  controllers: [HealthController, AuthController, SignupController, AccountController, CatalogController, OutfitsController, SocialController, NotificationsController, ChangesController, WardrobeController, PiecesController, DiscoveryController, SettingsController],
  providers: [
    PrismaService, Present, AuthService, SignupService, AccountService, AccountPurge, Mailer, OutfitsService, DailyDrops, Progress, Access, NotificationsService, Changes, SocialService, WardrobeService, Pieces, Discovery, SettingsService, RateLimiter,
    { provide: APP_GUARD, useClass: AuthGuard },
    { provide: APP_GUARD, useClass: RateLimitGuard },
    { provide: APP_FILTER, useClass: ProblemFilter },
  ],
})
export class AppModule {}
