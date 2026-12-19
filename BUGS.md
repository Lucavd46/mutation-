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
| B-011 | e-lab/photos | 16 pièces sans photo fidèle (chaussures skate/trail/plateforme, accessoires) | 04 | ouvert |
