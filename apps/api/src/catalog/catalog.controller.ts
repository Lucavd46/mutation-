import { Controller, Get, Query } from '@nestjs/common';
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

  /** Catalogue complet (≈ 50 pièces au MVP) : pagination simple par limite, filtres family/category/q. */
  @Public() @Get('garments')
  async garments(@Query('family') family?: string, @Query('category') category?: string, @Query('q') q?: string, @Query('limit') limit?: string) {
    const fam = family?.toUpperCase();
    const rows = await this.db.garment.findMany({
      where: {
        status: 'ACTIVE', source: 'CATALOG',
        category: {
          ...(fam && (FAMILIES as readonly string[]).includes(fam) ? { family: fam as (typeof FAMILIES)[number] } : {}),
          ...(category ? { slug: category } : {}),
        },
        ...(q ? { name: { contains: q, mode: 'insensitive' as const } } : {}),
      },
      include: garmentInclude,
      orderBy: [{ category: { sortOrder: 'asc' } }, { usesCount: 'desc' }, { name: 'asc' }],
      take: Math.min(Math.max(Number(limit) || 100, 1), 200),
    });
    return { data: rows.map((g) => this.present.garment(g)), page: { nextCursor: null, hasMore: false } };
  }
}
