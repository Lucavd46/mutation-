/** node dist/report/main.js [--depuis AAAA-MM-JJ] [--au ISO] [--domaines a,b] [--json] : affiche le rapport, n'écrit et n'envoie rien. */
import { parseArgs } from 'node:util';
import { PrismaService } from '../prisma.service';
import { buildReport, toMarkdown } from './report';

const { values: v } = parseArgs({ options: { depuis: { type: 'string' }, au: { type: 'string' }, domaines: { type: 'string', default: 'test.invalid,example.com,example.org' }, json: { type: 'boolean' } } });
const to = v.au ? new Date(v.au) : new Date(), from = v.depuis ? new Date(v.depuis) : new Date(to.getTime() - 56 * 86400_000);
if (Number.isNaN(+to) || Number.isNaN(+from) || from >= to) { console.error('Dates refusées : --depuis avant --au, au format AAAA-MM-JJ.'); process.exit(2); }
const db = new PrismaService();
buildReport(db, { from, to, testDomains: v.domaines.split(',').map((d) => d.trim().toLowerCase()).filter(Boolean) })
  .then((r) => console.log(v.json ? JSON.stringify(r, null, 1) : toMarkdown(r)), (e) => { console.error(`Rapport impossible : ${e.message}`); process.exitCode = 1; })
  .finally(() => db.$disconnect());
