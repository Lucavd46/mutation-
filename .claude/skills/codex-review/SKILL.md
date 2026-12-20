---
name: codex-review
description: Obtenir une revue indépendante d'un diff ou d'une branche par Codex (OpenAI), avec repli sur une revue Claude indépendante si Codex n'est pas utilisable.
---

# Revue indépendante (Codex)

## 1. Vérifier que Codex est utilisable — ne rien supposer
```bash
codex --version                                   # CLI installée par scripts/claude/setup-tools.sh
curl -s -o /dev/null -w '%{http_code}\n' -m 10 https://api.openai.com/v1/models   # 000 = hôte bloqué
codex login status
```
Codex exige : l'hôte `api.openai.com` autorisé dans l'environnement cloud ET une authentification (`CODEX_API_KEY`, à enregistrer comme secret réseau, jamais dans le dépôt).

## 2. Si Codex est utilisable
```bash
codex review --base main            # revue en lecture seule de la branche courante
codex exec --sandbox read-only "Revue critique de ce diff : …"
```
Rapporter les remarques telles quelles, puis indiquer pour chacune : retenue / rejetée (avec raison).
Sur un poste local, le plugin officiel `openai/codex-plugin-cc` (`/codex:review`, `/codex:adversarial-review`) fait la même chose.

## 3. Sinon : repli
Dire explicitement « Codex indisponible : <raison exacte> », puis lancer l'agent `independent-reviewer` (contexte vierge) avec le skill `requesting-code-review`. Ne jamais présenter cette revue comme venant de Codex.
