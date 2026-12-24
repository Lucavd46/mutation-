import { Controller, Get, Query } from '@nestjs/common';
import { badRequest } from '../common/problem';
import { queryStr, UUID_RE } from '../common/validate';
import { Public } from '../auth/auth.guard';
import { PrismaService } from '../prisma.service';
import { Present } from '../common/present';
import { garmentInclude } from '../outfits/includes';

const FAMILIES = ['TOP', 'OUTERWEAR', 'BOTTOM', 'FOOTWEAR', 'ACCESSORY'] as const;

@Controller('catalog')
export class CatalogController {
  constructor(private readonly db: PrismaService, private readonly present: Present) {}

  @Public() @Get('categories')
  async categories() {
    const cats = await this.db.category.findMany({ orderBy: { sortOrder: 'asc' } });
    return { data: cats.map((c) => ({ slug: c.slug, label: c.nameFr, family: c.family, isPrincipal: c.family !== 'ACCESSORY', sortOrder: c.sortOrder })) };
  }

  @Public() @Get('universes')
  async universes() {
    const tags = await this.db.styleTag.findMany({ orderBy: { sortOrder: 'asc' } });
    return { data: tags.map((t) => ({ slug: t.slug, label: t.nameFr })) };
  }

  /** Le studio charge jusqu’à 200 pièces. Un curseur permet de continuer sur les pages suivantes. */
  @Public() @Get('garments')
  async garments(@Query('family') familyRaw?: string, @Query('category') categoryRaw?: string, @Query('q') qRaw?: string, @Query('limit') limit?: string, @Query('cursor') cursor?: string) {
    if (limit !== undefined && (!/^[1-9][0-9]{0,2}$/.test(limit) || Number(limit) > 200)) {
      throw badRequest([{ field: 'limit', code: 'OUT_OF_RANGE' }]);
    }
    const [family, category, q] = [queryStr('family', familyRaw), queryStr('category', categoryRaw), queryStr('q', qRaw)];
    const size = Number(limit ?? 100);
    const id = typeof cursor === 'string' ? Buffer.from(cursor, 'base64url').toString('utf8') : '';
    if (cursor !== undefined && (!UUID_RE.test(id) || Buffer.from(id).toString('base64url') !== cursor)) {
      throw badRequest([{ field: 'cursor', code: 'INVALID_CURSOR' }]);
    }
    const fam = family?.toUpperCase();
    if (fam && !(FAMILIES as readonly string[]).includes(fam)) throw badRequest([{ field: 'family', code: 'ENUM' }]);
    const rows = await this.db.garment.findMany({
      where: {
        status: 'ACTIVE', source: 'CATALOG',
        category: {
          ...(fam ? { family: fam as (typeof FAMILIES)[number] } : {}),
          ...(category ? { slug: category } : {}),
        },
        ...(q ? { name: { contains: q.replace(/[\\%_]/g, '\\$&'), mode: 'insensitive' as const } } : {}),
      },
      include: garmentInclude,
      orderBy: [{ category: { sortOrder: 'asc' } }, { usesCount: 'desc' }, { name: 'asc' }, { id: 'asc' }],
      ...(id ? { cursor: { id }, skip: 1 } : {}),
      take: size + 1,
    });
    const hasMore = rows.length > size;
    const nextCursor = hasMore ? Buffer.from(rows[size - 1].id).toString('base64url') : null;
    return { data: rows.slice(0, size).map((g) => this.present.garment(g)), page: { nextCursor, hasMore } };
  }
}
