# BUGS

| ID | Zone | Description | Trouvé par | État |
|---|---|---|---|---|
| B-001 | prisma/integrity.sql | `lineage_new_code()` faisait échouer toute création de tenue racine | 09 (tests SQL) | corrigé |
| B-002 | prisma/integrity.sql | Parent inexistant renvoyait une erreur CHECK au lieu de la FK 23503 | 09 | corrigé |
| B-003 | prisma/schema.prisma | Index GIN sur `colors` supprimé par Prisma à chaque migration | 09 | corrigé (déclaré dans le schéma) |
| B-004 | prisma | L'index HNSW pgvector n'est pas exprimable en Prisma : `migrate diff` propose de le supprimer | 09 | ouvert, contournement documenté (DATABASE.md §12) |
| B-005 | prototypes/c-toner | Annotation « 2e vie du cargo » coupée au bord de l'écran | CTO (capture) | corrigé |
| B-006 | prototypes/b-specimen | Étiquette MUTATE en partie hors cadre sur la photo | 04-B | ouvert, mineur |
| B-007 | prototypes/b-specimen | 1 erreur console à l'ouverture de la page (vue par Playwright MCP le 20/12), non analysée | outillage (check-tools) | ouvert, à qualifier |
