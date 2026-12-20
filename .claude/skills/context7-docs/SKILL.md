---
name: context7-docs
description: Obtenir la documentation à jour d'une bibliothèque (Flutter, Riverpod, NestJS, Fastify, Prisma 7.10, BullMQ, pgvector…) avant d'écrire ou de corriger du code qui en dépend.
---

# Documentation technique à jour (Context7)

Les versions du projet sont fixées par `DECISIONS.md` (D-016 : Prisma 7.10.x, Flutter 3.50, Riverpod 3, NestJS sur Fastify, Node 26…). Ne jamais écrire une API de mémoire.

1. **Outils MCP `context7`** s'ils sont chargés (`resolve-library-id` puis `query-docs`) : passer la version exacte du projet dans la requête.
   Sources possibles : `.mcp.json` (session cloud simple, exige l'hôte `context7.com` autorisé), plugin `context7` ou connecteur Context7 sur claude.ai.
2. **Repli si Context7 est indisponible** (outil absent, `fetch failed`) : WebSearch puis WebFetch sur la documentation officielle, ou lire le code source du paquet sur GitHub / le registre npm / pub.dev à la version exacte.
3. Citer la source (URL + version) dans la réponse ou la PR. Si aucune source n'a pu être consultée, le dire.
