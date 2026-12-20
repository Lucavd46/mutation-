# BUGS

| ID | Zone | Description | Trouvé par | État |
|---|---|---|---|---|
| B-001 | prisma/integrity.sql | `lineage_new_code()` faisait échouer toute création de tenue racine | 09 (tests SQL) | corrigé |
| B-002 | prisma/integrity.sql | Parent inexistant renvoyait une erreur CHECK au lieu de la FK 23503 | 09 | corrigé |
| B-003 | prisma/schema.prisma | Index GIN sur `colors` supprimé par Prisma à chaque migration | 09 | corrigé (déclaré dans le schéma) |
| B-004 | prisma | L'index HNSW pgvector n'est pas exprimable en Prisma : `migrate diff` propose de le supprimer | 09 | ouvert, contournement documenté (DATABASE.md §12) |
| B-005 | prototypes/c-toner | Annotation « 2e vie du cargo » coupée au bord de l'écran | CTO (capture) | corrigé |
| B-006 | prototypes/b-specimen | Étiquette MUTATE en partie hors cadre sur la photo | 04-B | ouvert, mineur |
| B-007 | e-lab/core | Contenu sous la barre d'état sur les écrans qui défilent | Critique UX | corrigé |
| B-008 | e-lab/feed | Mes tenues signées « @toi » au lieu du pseudo | Critique UX | corrigé (M.me()) |
| B-009 | e-lab/explore | Retour impossible depuis un arbre ouvert par un code MT- | 04 | corrigé |
| B-010 | e-lab/topbar | Interligne d'Anton qui coupe les accents des capitales dans la barre de titre | 04 | ouvert (contourné sur Battle) |
| B-011 | e-lab/photos | Pièces sans photo fidèle : 5 restantes (hightop_white_grey, platform_white, bag_crossbody, chain_silver, scarf_football) | 04 | ouvert (16 → 5) |
| B-012 | e-lab/feed | Baskets coupées dans l'aperçu de mutation | luca | corrigé |
| B-013 | e-lab/core | `navigator.vibrate` bloqué par Chrome avant le premier geste (erreur console) | Rendu | corrigé |
| B-014 | e-lab/profile | Tenue de couverture du profil limitée par le format large (~66 % de la hauteur) | CTO | ouvert, mineur |
| B-015 | prototypes/b-specimen | 1 erreur console à l'ouverture de la page (vue par Playwright MCP le 20/12), non analysée | outillage (check-tools) | ouvert, à qualifier |
