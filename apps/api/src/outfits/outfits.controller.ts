import { Body, Controller, Delete, Get, Header, Headers, HttpCode, Param, Post, Query, Res } from '@nestjs/common';
import type { FastifyReply } from 'fastify';
import { AuthUser, CurrentUser, Public } from '../auth/auth.guard';
import { OutfitsService } from './outfits.service';
import { DailyDrops } from './daily-drops';
import { Progress } from './progress';
import { RateLimit } from '../common/rate-limit';

@Controller()
export class OutfitsController {
  constructor(private readonly outfits: OutfitsService, private readonly drops: DailyDrops, private readonly progress: Progress) {}

  @Public() @Get('daily-drops/current') @Header('cache-control', 'no-store')
  currentDrop(@Query('market') market?: string, @CurrentUser() u?: AuthUser) {
    return this.drops.current(u?.id, market);
  }

  @Public() @Get('daily-drops') @Header('cache-control', 'no-store')
  pastDrops(@Query('cursor') cursor?: string, @Query('limit') limit?: string, @CurrentUser() u?: AuthUser) {
    return this.drops.archives(u?.id, cursor, limit);
  }

  @Public() @Get('daily-drops/:id') @Header('cache-control', 'no-store')
  drop(@Param('id') id: string, @CurrentUser() u?: AuthUser) {
    return this.drops.get(id, u?.id);
  }

  @Get('me/progress') @Header('cache-control', 'no-store')
  myProgress(@CurrentUser() u: AuthUser) {
    return this.progress.read(u.id);
  }

  @RateLimit('publish', 20, 60_000, 'user') @Post('outfits') @HttpCode(201)
  publish(@CurrentUser() u: AuthUser, @Body() body: any, @Headers('idempotency-key') key?: string) {
    return this.outfits.publish(u.id, this.outfits.parse(body, false), undefined, key);
  }

  @Public() @Get('outfits/:id')
  get(@Param('id') id: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.get(id, u?.id);
  }

  @Delete('outfits/:id') @HttpCode(204)
  remove(@Param('id') id: string, @CurrentUser() u: AuthUser) {
    return this.outfits.remove(u.id, id);
  }

  @RateLimit('publish', 20, 60_000, 'user') @Post('outfits/:id/mutations') @HttpCode(201)
  async mutate(@Param('id') id: string, @CurrentUser() u: AuthUser, @Body() body: any, @Res({ passthrough: true }) res: FastifyReply, @Headers('idempotency-key') key?: string) {
    const child = await this.outfits.publish(u.id, this.outfits.parse(body, true), id, key);
    res.header('location', `/v1/outfits/${child.id}`);
    return child;
  }

  @Public() @Get('outfits/:id/mutations')
  children(@Param('id') id: string, @Query('cursor') cursor?: string, @Query('limit') limit?: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.children(id, cursor, limit, u?.id);
  }

  @Public() @Get('outfits/:id/lineage')
  lineage(@Param('id') id: string, @Query('depth') depth?: string, @Query('limit') limit?: string, @Query('cursor') cursor?: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.lineage(id, depth, limit, cursor, u?.id);
  }

  @Public() @Get('feed') @Header('cache-control', 'no-store')
  feed(@Query('cursor') cursor?: string, @Query('limit') limit?: string, @Query('mode') mode?: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.feed(cursor, limit, u?.id, mode);
  }

  @Public() @Get('relays') @Header('cache-control', 'no-store')
  relays(@Query('family') family?: string, @Query('cursor') cursor?: string, @Query('limit') limit?: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.relays(family, cursor, limit, u?.id);
  }

  @Get('me/outfits')
  mine(@CurrentUser() u: AuthUser, @Query('cursor') cursor?: string, @Query('limit') limit?: string) {
    return this.outfits.byAuthor(u.id, cursor, limit, u.id);
  }

}
