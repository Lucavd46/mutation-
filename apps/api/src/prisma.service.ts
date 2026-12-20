import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from './generated/prisma/client';

/** Client Prisma 7 (adaptateur pg). L'URL vient de DATABASE_URL. */
@Injectable()
export class PrismaService extends PrismaClient implements OnModuleDestroy {
  constructor() {
    const url = process.env.DATABASE_URL;
    if (!url) throw new Error('DATABASE_URL manquant');
    super({ adapter: new PrismaPg({ connectionString: url }) });
  }
  async onModuleDestroy() {
    await this.$disconnect();
  }
}
