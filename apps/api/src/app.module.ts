import { Controller, Get, Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth/auth.controller';
import { AuthGuard, Public } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { CatalogController } from './catalog/catalog.controller';
import { Present } from './common/present';
import { ProblemFilter } from './common/problem';
import { OutfitsController } from './outfits/outfits.controller';
import { OutfitsService } from './outfits/outfits.service';
import { DailyDrops } from './outfits/daily-drops';
import { Progress } from './outfits/progress';
import { PrismaService } from './prisma.service';
import { Access } from './social/access';
import { NotificationsController, NotificationsService } from './social/notifications';
import { SocialController, SocialService } from './social/social';
import { WardrobeController, WardrobeService } from './social/wardrobe';

@Controller()
class HealthController {
  constructor(private readonly db: PrismaService) {}
  @Public() @Get('health')
  async health() {
    await this.db.$queryRaw`SELECT 1`;
    return { status: 'ok', db: 'ok', version: '0.4.0' };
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
  controllers: [HealthController, AuthController, CatalogController, OutfitsController, SocialController, NotificationsController, WardrobeController],
  providers: [
    PrismaService, Present, AuthService, OutfitsService, DailyDrops, Progress, Access, NotificationsService, SocialService, WardrobeService,
    { provide: APP_GUARD, useClass: AuthGuard },
    { provide: APP_FILTER, useClass: ProblemFilter },
  ],
})
export class AppModule {}
