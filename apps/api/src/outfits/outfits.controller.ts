import { Body, Controller, Get, Header, HttpCode, Param, Post, Query, Res } from '@nestjs/common';
import type { FastifyReply } from 'fastify';
import { AuthUser, CurrentUser, Public } from '../auth/auth.guard';
import { OutfitsService } from './outfits.service';
import { DailyDrops } from './daily-drops';
import { Progress } from './progress';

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

  @Post('outfits') @HttpCode(201)
  publish(@CurrentUser() u: AuthUser, @Body() body: any) {
    return this.outfits.publish(u.id, this.outfits.parse(body, false));
  }

  @Public() @Get('outfits/:id')
  get(@Param('id') id: string, @CurrentUser() u?: AuthUser) {
    return this.outfits.get(id, u?.id);
  }

  @Post('outfits/:id/mutations') @HttpCode(201)
  async mutate(@Param('id') id: string, @CurrentUser() u: AuthUser, @Body() body: any, @Res({ passthrough: true }) res: FastifyReply) {
    const child = await this.outfits.publish(u.id, this.outfits.parse(body, true), id);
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

  @Get('me/outfits')
  mine(@CurrentUser() u: AuthUser, @Query('cursor') cursor?: string, @Query('limit') limit?: string) {
    return this.outfits.byAuthor(u.id, cursor, limit, u.id);
  }

}
