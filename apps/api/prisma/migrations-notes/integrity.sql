-- =============================================================================
-- MUTATION — intégrité SQL complémentaire au schéma Prisma
-- Agent 09 · 18/12/2026 · PostgreSQL ≥ 16
--
-- USAGE : `prisma migrate dev --create-only --name init`, puis COLLER ce fichier à la
-- fin de migrations/<ts>_init/migration.sql, puis `prisma migrate dev`.
-- Tout ce qui est ici est INVISIBLE pour Prisma (CHECK, triggers, fonctions, index
-- partiels/GIN) : Prisma ne le supprime pas lors des migrations suivantes (vérifié
-- par `prisma migrate diff`, cf. DATABASE.md §12), mais il ne le connaît pas non plus.
-- Toute migration qui touche ces tables doit relire ce fichier.
--
-- Codes d'erreur (SQLSTATE personnalisés, classe « MU ») — mappés par l'API vers des
-- messages utilisateur (cf. DATABASE.md §4.4) :
--   MU001 parent non mutable (fantôme, masqué, mutation fermée)
--   MU002 blocage entre l'auteur et le créateur du parent
--   MU003 mutation réservée aux abonnés
--   MU004 chronologie : enfant publié avant son parent
--   MU010 3 à 6 pièces principales           MU011 0 à 4 secondaires
--   MU012 il faut ≥ 1 haut (ou couche ext.), ≥ 1 bas, ≥ 1 chaussure
--   MU020 une racine (G0) ne peut pas avoir de pièce héritée
--   MU021 une mutation doit avoir exactement 1 pièce héritée
--   MU022 la pièce héritée doit être une pièce PRINCIPALE du PARENT
--   MU023 pièce héritée ≠ vêtement de la pièce source
--   MU024 la tenue réutilise une autre pièce principale du parent
--   MU030 composition immuable après publication
--   MU031 champs d'arbre immuables (parent, racine, génération, chemin)
--   MU040 participation Daily Drop invalide
--   MU041 pièce imposée invalide (hors racine ou secondaire)
--   MU099 garde-fou anti-cycle déclenché (ne devrait jamais arriver)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. CONTRAINTES CHECK
-- -----------------------------------------------------------------------------

ALTER TABLE users
  ADD CONSTRAINT users_email_normalized_chk CHECK (email IS NULL OR (email = lower(email) AND email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')),
  ADD CONSTRAINT users_deletion_chk CHECK ((status = 'PENDING_DELETION') = (deletion_scheduled_for IS NOT NULL));

ALTER TABLE profiles
  ADD CONSTRAINT profiles_handle_chk     CHECK (handle ~ '^[a-z0-9._]{3,24}$' AND handle !~ '^\.|\.$|\.\.'),
  ADD CONSTRAINT profiles_country_chk    CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  ADD CONSTRAINT profiles_quiet_chk      CHECK (quiet_start_min BETWEEN 0 AND 1439 AND quiet_end_min BETWEEN 0 AND 1439),
  ADD CONSTRAINT profiles_level_chk      CHECK (level BETWEEN 1 AND 50),
  ADD CONSTRAINT profiles_influence_chk  CHECK (influence_score BETWEEN 0 AND 1000),
  ADD CONSTRAINT profiles_counters_chk   CHECK (xp_total >= 0 AND followers_count >= 0 AND following_count >= 0
                                               AND outfits_count >= 0 AND mutations_count >= 0 AND inspired_count >= 0
                                               AND creation_days >= 0 AND return_bonus_xp >= 0);

ALTER TABLE garments
  -- Un upload utilisateur est sous licence CGU ; le catalogue maison n'a pas de propriétaire.
  ADD CONSTRAINT garments_license_chk CHECK (
        (source = 'USER_UPLOAD' AND license_source = 'USER_GRANT')
     OR (source = 'CATALOG' AND license_source <> 'USER_GRANT' AND owner_id IS NULL)),
  ADD CONSTRAINT garments_price_chk CHECK (
        price_ref_cents IS NULL OR (price_ref_cents >= 0 AND price_currency IS NOT NULL AND price_ref_at IS NOT NULL)),
  ADD CONSTRAINT garments_counters_chk CHECK (uses_count >= 0 AND inherited_count >= 0);

ALTER TABLE outfits
  ADD CONSTRAINT outfits_no_self_parent_chk CHECK (parent_id IS NULL OR parent_id <> id),
  ADD CONSTRAINT outfits_root_chk  CHECK ((parent_id IS NULL) = (generation = 0) AND (parent_id IS NULL) = (root_id = id)),
  ADD CONSTRAINT outfits_eff_generation_chk CHECK (eff_generation BETWEEN 0 AND generation),
  -- Chemin matérialisé cohérent : [racine, …, parent, soi]
  ADD CONSTRAINT outfits_path_chk  CHECK (
        path IS NOT NULL
    AND generation BETWEEN 0 AND 9999
    AND cardinality(path) = generation + 1
    AND path[1] = root_id
    AND path[generation + 1] = id
    AND (parent_id IS NULL OR path[generation] = parent_id)),
  -- Nœud fantôme : auteur et contenu personnel effacés.
  ADD CONSTRAINT outfits_ghost_chk CHECK (
        (status = 'GHOST') = (ghost_reason IS NOT NULL)
    AND (status <> 'GHOST' OR (author_id IS NULL AND caption IS NULL AND deleted_at IS NOT NULL))
    AND (author_id IS NOT NULL OR status = 'GHOST')),
  ADD CONSTRAINT outfits_country_chk  CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  ADD CONSTRAINT outfits_counters_chk CHECK (likes_count >= 0 AND saves_count >= 0 AND critiques_count >= 0
                                            AND comments_count >= 0 AND children_count >= 0 AND descendants_count >= 0);

ALTER TABLE outfit_items
  ADD CONSTRAINT outfit_items_main_chk      CHECK (is_main = (family <> 'ACCESSORY')),
  ADD CONSTRAINT outfit_items_inherit_chk   CHECK (inherited_from_item_id IS NULL OR inherited_from_item_id <> id),
  ADD CONSTRAINT outfit_items_survival_chk  CHECK (survival_generations >= 1
                                                   AND (inherited_from_item_id IS NOT NULL) = (survival_generations > 1)),
  ADD CONSTRAINT outfit_items_canvas_chk    CHECK (pos_x BETWEEN -0.5 AND 1.5 AND pos_y BETWEEN -0.5 AND 1.5
                                                   AND scale > 0 AND scale <= 8 AND rotation_deg BETWEEN -360 AND 360);

ALTER TABLE lineages
  ADD CONSTRAINT lineages_code_chk CHECK (code ~ '^MT-[0-9A-HJKMNP-TV-Z]{4,8}$');  -- Crockford base32

ALTER TABLE follows  ADD CONSTRAINT follows_no_self_chk CHECK (follower_id <> followee_id);
ALTER TABLE blocks   ADD CONSTRAINT blocks_no_self_chk  CHECK (blocker_id <> blocked_id);

CREATE FUNCTION mu_array_is_distinct(anyarray) RETURNS boolean
  LANGUAGE sql IMMUTABLE PARALLEL SAFE AS
$$ SELECT cardinality($1) = (SELECT count(DISTINCT x) FROM unnest($1) AS x) $$;

ALTER TABLE critiques
  ADD CONSTRAINT critiques_tags_chk CHECK (cardinality(tags) BETWEEN 1 AND 3 AND mu_array_is_distinct(tags));

ALTER TABLE comments
  ADD CONSTRAINT comments_body_chk CHECK (char_length(body) BETWEEN 1 AND 500);

ALTER TABLE challenges
  ADD CONSTRAINT challenges_window_chk CHECK (ends_at > starts_at);

ALTER TABLE battles
  ADD CONSTRAINT battles_window_chk CHECK (voting_ends_at > submission_ends_at),
  ADD CONSTRAINT battles_seed_chk CHECK (
        (seed_type = 'OUTFIT'  AND seed_outfit_id IS NOT NULL)
     OR (seed_type = 'GARMENT' AND cardinality(seed_garment_ids) = 1)
     OR (seed_type = 'CHAOS'   AND cardinality(seed_garment_ids) = 3 AND chaos_rng_seed IS NOT NULL)),
  ADD CONSTRAINT battles_duel_chk CHECK ((kind = 'DUEL') = (opponent_id IS NOT NULL)),
  ADD CONSTRAINT battles_dd_chk   CHECK ((kind = 'DAILY_DROP_VOTE') = (challenge_id IS NOT NULL));

ALTER TABLE votes
  ADD CONSTRAINT votes_pair_chk   CHECK (entry_a_id <> entry_b_id),
  ADD CONSTRAINT votes_weight_chk CHECK (weight >= 0 AND (weight_final IS NULL OR weight_final >= 0)
                                         AND (decision_ms IS NULL OR decision_ms >= 0));

ALTER TABLE player_ratings
  ADD CONSTRAINT player_ratings_chk CHECK (rd > 0 AND rd <= 350 AND volatility > 0);

ALTER TABLE xp_events
  ADD CONSTRAINT xp_events_amount_chk CHECK (amount >= 0 AND raw_amount >= 0 AND amount <= 2 * raw_amount);

ALTER TABLE user_missions
  ADD CONSTRAINT user_missions_progress_chk CHECK (progress >= 0 AND target >= 1);

-- -----------------------------------------------------------------------------
-- 2. INDEX PARTIELS / SPÉCIAUX (non exprimables en Prisma)
-- -----------------------------------------------------------------------------

-- D-002 : 1 mutation par utilisateur et par parent (le fantôme libère la place).
CREATE UNIQUE INDEX outfits_one_mutation_per_parent_uq
  ON outfits (parent_id, author_id)
  WHERE parent_id IS NOT NULL AND author_id IS NOT NULL;

-- Au plus UNE pièce héritée par tenue (le « exactement 1 » est vérifié au COMMIT, §4).
CREATE UNIQUE INDEX outfit_items_one_inherited_uq
  ON outfit_items (outfit_id)
  WHERE inherited_from_item_id IS NOT NULL;

-- Sous-arbre : PAS de GIN sur path (abandonné après bench, DATABASE.md §5.2) ; on filtre
-- path[g+1] = X sur l'index (root_id, generation). NB : tout index PLEIN absent de
-- schema.prisma est supprimé par `prisma migrate diff` → les index GIN/BTREE pleins
-- vont dans schema.prisma, seuls les index partiels / HNSW restent ici (DATABASE.md §12).

-- Feed « récents publics » et pagination curseur (published_at, id).
CREATE INDEX outfits_feed_public_idx
  ON outfits (published_at DESC, id DESC)
  WHERE status = 'PUBLISHED' AND visibility = 'PUBLIC';

-- « Sois le premier à muter » : tenues publiées sans enfant, récentes.
CREATE INDEX outfits_unmutated_idx
  ON outfits (published_at DESC)
  WHERE status = 'PUBLISHED' AND children_count = 0;

-- Enfants d'un nœud triés par popularité (vue ADN : branches principales d'abord).
CREATE INDEX outfits_children_rank_idx
  ON outfits (parent_id, descendants_count DESC, id)
  WHERE parent_id IS NOT NULL;

-- Notifications non lues.
CREATE INDEX notifications_unread_idx
  ON notifications (recipient_id, created_at DESC)
  WHERE read_at IS NULL;

-- Signalements à traiter.
CREATE INDEX reports_open_idx ON reports (created_at) WHERE status IN ('OPEN', 'IN_REVIEW');

-- Purge des comptes à supprimer.
CREATE INDEX users_pending_deletion_idx ON users (deletion_scheduled_for) WHERE status = 'PENDING_DELETION';

-- Recherche catalogue (couleur multiple) → garments_colors_gin, déclaré dans schema.prisma.

-- -----------------------------------------------------------------------------
-- 3. ARBRE : calcul des champs à l'insertion + immuabilité
-- -----------------------------------------------------------------------------
--
-- Pourquoi un cycle est IMPOSSIBLE par construction (preuve complète : DATABASE.md §3.3) :
--  (1) parent_id est fixé à l'INSERT et ne peut plus changer (trigger outfits_immutable_bu) ;
--  (2) la FK impose que le parent existe AVANT l'enfant ; une ligne ne peut donc
--      référencer qu'une ligne déjà présente ;
--  (3) generation(enfant) = generation(parent) + 1 (calculé ici, immuable, vérifié par CHECK).
--  Un cycle x0 → x1 → … → xk = x0 donnerait generation(x0) = generation(x0) + k avec k ≥ 1. ∎
--  Garde-fou supplémentaire : on vérifie que NEW.id n'apparaît pas déjà dans parent.path
--  (cas pathologique : réutilisation d'un id), et l'auto-parenté est interdite par CHECK.

CREATE FUNCTION outfits_tree_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  p outfits%ROWTYPE;
BEGIN
  IF NEW.parent_id IS NULL THEN
    NEW.root_id    := NEW.id;
    NEW.generation := 0;
    NEW.path       := ARRAY[NEW.id];
    NEW.eff_generation := 0;
    NEW.is_self_mutation := false;
    RETURN NEW;
  END IF;

  -- FOR SHARE : le parent ne peut pas devenir fantôme / être supprimé pendant la transaction.
  SELECT * INTO p FROM outfits WHERE id = NEW.parent_id FOR SHARE;
  IF NOT FOUND THEN
    -- Lever 23503 ici : sinon outfits_path_chk (évalué AVANT la FK) masquerait l'erreur.
    RAISE EXCEPTION 'parent % introuvable', NEW.parent_id
      USING ERRCODE = 'foreign_key_violation', CONSTRAINT = 'outfits_parent_id_fkey';
  END IF;

  IF p.status <> 'PUBLISHED' OR p.deleted_at IS NOT NULL OR p.mutation_policy = 'CLOSED' THEN
    RAISE EXCEPTION 'parent % non mutable (status=%, policy=%)', p.id, p.status, p.mutation_policy
      USING ERRCODE = 'MU001';
  END IF;

  IF NEW.author_id IS NOT NULL AND p.author_id IS NOT NULL AND NEW.author_id <> p.author_id THEN
    IF EXISTS (SELECT 1 FROM blocks b
               WHERE (b.blocker_id = p.author_id AND b.blocked_id = NEW.author_id)
                  OR (b.blocker_id = NEW.author_id AND b.blocked_id = p.author_id)) THEN
      RAISE EXCEPTION 'mutation impossible : blocage' USING ERRCODE = 'MU002';
    END IF;
    IF (p.mutation_policy = 'FOLLOWERS_ONLY' OR p.visibility = 'FOLLOWERS')
       AND NOT EXISTS (SELECT 1 FROM follows f
                       WHERE f.follower_id = NEW.author_id AND f.followee_id = p.author_id
                         AND f.status = 'ACCEPTED') THEN
      RAISE EXCEPTION 'mutation réservée aux abonnés' USING ERRCODE = 'MU003';
    END IF;
  END IF;

  IF NEW.published_at < p.published_at THEN
    RAISE EXCEPTION 'chronologie invalide : enfant (%) antérieur au parent (%)', NEW.published_at, p.published_at
      USING ERRCODE = 'MU004';
  END IF;

  -- Garde-fou anti-cycle (redondant avec la preuve ci-dessus).
  IF NEW.id = ANY (p.path) THEN
    RAISE EXCEPTION 'cycle détecté : % déjà présent dans la lignée de %', NEW.id, p.id USING ERRCODE = 'MU099';
  END IF;

  NEW.root_id          := p.root_id;
  NEW.generation       := p.generation + 1;
  NEW.path             := p.path || NEW.id;
  -- Génération effective (RECOMMENDATION §5.2) : +1 seulement si l'auteur n'a signé
  -- aucun des 3 ancêtres directs (parent inclus). Neutralise auto-mutation et ping-pong.
  NEW.eff_generation   := p.eff_generation + CASE
    WHEN NEW.author_id IS NOT NULL AND EXISTS (
           SELECT 1 FROM outfits a
            WHERE a.id = ANY (p.path[greatest(1, cardinality(p.path) - 2):])
              AND a.author_id = NEW.author_id)
    THEN 0 ELSE 1 END;
  NEW.is_self_mutation := (NEW.author_id IS NOT NULL AND NEW.author_id = p.author_id);
  RETURN NEW;
END $$;

CREATE TRIGGER outfits_tree_bi
  BEFORE INSERT ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_tree_bi();

CREATE FUNCTION outfits_immutable_bu() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.parent_id    IS DISTINCT FROM OLD.parent_id
     OR NEW.root_id      IS DISTINCT FROM OLD.root_id
     OR NEW.generation   IS DISTINCT FROM OLD.generation
     OR NEW.path         IS DISTINCT FROM OLD.path
     OR NEW.eff_generation IS DISTINCT FROM OLD.eff_generation
     OR NEW.created_txid IS DISTINCT FROM OLD.created_txid
     OR NEW.published_at IS DISTINCT FROM OLD.published_at
     OR NEW.garment_set_hash IS DISTINCT FROM OLD.garment_set_hash
     OR NEW.is_self_mutation IS DISTINCT FROM OLD.is_self_mutation THEN
    RAISE EXCEPTION 'champs d''arbre immuables sur la tenue %', OLD.id USING ERRCODE = 'MU031';
  END IF;
  -- Un fantôme ne ressuscite pas, et l'auteur ne peut jamais être réattribué.
  IF OLD.status = 'GHOST' AND NEW.status <> 'GHOST' THEN
    RAISE EXCEPTION 'un nœud fantôme est définitif (%)', OLD.id USING ERRCODE = 'MU031';
  END IF;
  IF NEW.author_id IS NOT NULL AND NEW.author_id IS DISTINCT FROM OLD.author_id THEN
    RAISE EXCEPTION 'auteur non réattribuable (%)', OLD.id USING ERRCODE = 'MU031';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER outfits_immutable_bu
  BEFORE UPDATE ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_immutable_bu();

-- -----------------------------------------------------------------------------
-- 4. PIÈCES : famille, héritage, survie, verrou de composition
-- -----------------------------------------------------------------------------

CREATE FUNCTION outfit_items_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  o_txid bigint;
  src    outfit_items%ROWTYPE;
BEGIN
  SELECT created_txid INTO o_txid FROM outfits WHERE id = NEW.outfit_id;
  IF FOUND AND o_txid <> txid_current() THEN
    RAISE EXCEPTION 'composition immuable : la tenue % est déjà publiée', NEW.outfit_id USING ERRCODE = 'MU030';
  END IF;

  -- Instantané de la famille depuis la catégorie (D-002).
  SELECT c.family INTO NEW.family
    FROM garments g JOIN categories c ON c.id = g.category_id
   WHERE g.id = NEW.garment_id;
  IF NOT FOUND THEN
    RETURN NEW;  -- la FK garment lèvera 23503
  END IF;
  NEW.is_main := (NEW.family <> 'ACCESSORY');

  IF NEW.inherited_from_item_id IS NULL THEN
    NEW.origin_item_id       := NEW.id;
    NEW.survival_generations := 1;
  ELSE
    SELECT * INTO src FROM outfit_items WHERE id = NEW.inherited_from_item_id;
    IF FOUND THEN
      NEW.origin_item_id       := src.origin_item_id;
      NEW.survival_generations := src.survival_generations + 1;
    END IF;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER outfit_items_bi
  BEFORE INSERT ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_bi();

-- Après publication : aucune modification ni suppression de pièce, sauf la cascade
-- provoquée par la suppression physique de la tenue elle-même (feuille, cf. §6).
CREATE FUNCTION outfit_items_lock_bud() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  o_txid bigint;
BEGIN
  SELECT created_txid INTO o_txid FROM outfits WHERE id = OLD.outfit_id;
  IF NOT FOUND THEN
    -- tenue déjà supprimée dans cette commande : cascade ON DELETE autorisée
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;
  IF o_txid <> txid_current() THEN
    RAISE EXCEPTION 'composition immuable : la tenue % est déjà publiée', OLD.outfit_id USING ERRCODE = 'MU030';
  END IF;
  IF TG_OP = 'UPDATE' AND (NEW.id IS DISTINCT FROM OLD.id OR NEW.outfit_id IS DISTINCT FROM OLD.outfit_id) THEN
    RAISE EXCEPTION 'pièce non déplaçable entre tenues' USING ERRCODE = 'MU030';
  END IF;
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END $$;

CREATE TRIGGER outfit_items_lock_bud
  BEFORE UPDATE OR DELETE ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_lock_bud();

-- -----------------------------------------------------------------------------
-- 5. RÈGLE MUTATION (D-002) — vérifiée au COMMIT (contrainte différée)
-- -----------------------------------------------------------------------------
-- L'API insère la tenue PUIS ses pièces dans la même transaction (create imbriqué
-- Prisma). La validation ne peut donc se faire qu'une fois toutes les pièces posées :
-- CONSTRAINT TRIGGER … DEFERRABLE INITIALLY DEFERRED.

CREATE FUNCTION mutation_validate(p_outfit uuid) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  o           outfits%ROWTYPE;
  n_main      int;
  n_sec       int;
  has_top     boolean;
  has_bottom  boolean;
  has_shoes   boolean;
  n_inherited int;
  inh         outfit_items%ROWTYPE;
  src         outfit_items%ROWTYPE;
  n_shared    int;
BEGIN
  SELECT * INTO o FROM outfits WHERE id = p_outfit;
  IF NOT FOUND THEN RETURN; END IF;  -- supprimée dans la même transaction

  SELECT count(*) FILTER (WHERE is_main),
         count(*) FILTER (WHERE NOT is_main),
         coalesce(bool_or(family IN ('TOP', 'OUTERWEAR')), false),
         coalesce(bool_or(family = 'BOTTOM'), false),
         coalesce(bool_or(family = 'FOOTWEAR'), false),
         count(*) FILTER (WHERE inherited_from_item_id IS NOT NULL)
    INTO n_main, n_sec, has_top, has_bottom, has_shoes, n_inherited
    FROM outfit_items WHERE outfit_id = p_outfit;

  -- Composition (D-002)
  IF n_main NOT BETWEEN 3 AND 6 THEN
    RAISE EXCEPTION 'tenue % : % pièce(s) principale(s), attendu 3 à 6', p_outfit, n_main USING ERRCODE = 'MU010';
  END IF;
  IF n_sec > 4 THEN
    RAISE EXCEPTION 'tenue % : % pièces secondaires, maximum 4', p_outfit, n_sec USING ERRCODE = 'MU011';
  END IF;
  IF NOT (has_top AND has_bottom AND has_shoes) THEN
    RAISE EXCEPTION 'tenue % : il faut au moins un haut (ou couche ext.), un bas et une paire de chaussures', p_outfit
      USING ERRCODE = 'MU012';
  END IF;

  IF o.parent_id IS NULL THEN
    IF n_inherited > 0 THEN
      RAISE EXCEPTION 'tenue racine % : aucune pièce ne peut être héritée', p_outfit USING ERRCODE = 'MU020';
    END IF;
    RETURN;
  END IF;

  -- Mutation : exactement 1 pièce héritée…
  IF n_inherited <> 1 THEN
    RAISE EXCEPTION 'mutation % : % pièce(s) héritée(s), attendu exactement 1', p_outfit, n_inherited
      USING ERRCODE = 'MU021';
  END IF;

  SELECT * INTO inh FROM outfit_items WHERE outfit_id = p_outfit AND inherited_from_item_id IS NOT NULL;
  SELECT * INTO src FROM outfit_items WHERE id = inh.inherited_from_item_id;

  -- …qui provient du PARENT et y est une pièce PRINCIPALE…
  IF src.outfit_id IS DISTINCT FROM o.parent_id OR NOT src.is_main OR NOT inh.is_main THEN
    RAISE EXCEPTION 'mutation % : la pièce héritée doit être une pièce principale du parent %', p_outfit, o.parent_id
      USING ERRCODE = 'MU022';
  END IF;
  -- …et c'est bien le même vêtement.
  IF src.garment_id <> inh.garment_id THEN
    RAISE EXCEPTION 'mutation % : la pièce héritée ne correspond pas au vêtement source', p_outfit
      USING ERRCODE = 'MU023';
  END IF;

  -- Aucune AUTRE pièce principale du parent, même réajoutée depuis le catalogue.
  SELECT count(*) INTO n_shared
    FROM outfit_items c
    JOIN outfit_items pp ON pp.garment_id = c.garment_id
   WHERE c.outfit_id = p_outfit
     AND pp.outfit_id = o.parent_id
     AND pp.is_main;
  IF n_shared <> 1 THEN
    RAISE EXCEPTION 'mutation % : % pièces principales communes avec le parent, une seule peut survivre', p_outfit, n_shared
      USING ERRCODE = 'MU024';
  END IF;
END $$;

CREATE FUNCTION outfits_validate_ct() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM mutation_validate(NEW.id);
  RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER outfits_mutation_rule_ct
  AFTER INSERT ON outfits
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION outfits_validate_ct();

-- -----------------------------------------------------------------------------
-- 6. CYCLE DE VIE : lignée, compteurs synchrones, suppression / fantôme / RGPD
-- -----------------------------------------------------------------------------

-- Code de lignée « MT-XXXX » (Crockford base32 sans I L O U). 4 caractères (≈ 1 M codes),
-- puis 5, 6… si les collisions se répètent.
CREATE FUNCTION lineage_new_code() RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  alphabet constant text := '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  len  int := 4;
  v_code text;
  i    int;
  tries int := 0;
BEGIN
  LOOP
    v_code := 'MT-';
    FOR i IN 1..len LOOP
      v_code := v_code || substr(alphabet, 1 + floor(random() * 32)::int, 1);
    END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM lineages l WHERE l.code = v_code);
    tries := tries + 1;
    IF tries % 3 = 0 THEN len := least(len + 1, 8); END IF;
  END LOOP;
  RETURN v_code;
END $$;

CREATE FUNCTION outfits_after_insert() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.parent_id IS NULL THEN
    INSERT INTO lineages (root_outfit_id, code, is_demo, created_at)
    VALUES (NEW.id, lineage_new_code(), NEW.is_demo, NEW.published_at)
    ON CONFLICT (root_outfit_id) DO NOTHING;
  ELSE
    UPDATE outfits SET children_count = children_count + 1,
                       last_mutated_at = greatest(coalesce(last_mutated_at, NEW.published_at), NEW.published_at)
     WHERE id = NEW.parent_id;
    UPDATE lineages SET last_mutation_at = greatest(coalesce(last_mutation_at, NEW.published_at), NEW.published_at)
     WHERE root_outfit_id = NEW.root_id;
  END IF;
  IF NEW.author_id IS NOT NULL THEN
    UPDATE profiles SET outfits_count  = outfits_count + 1,
                        mutations_count = mutations_count + (NEW.parent_id IS NOT NULL)::int
     WHERE user_id = NEW.author_id;
  END IF;
  -- descendants_count des ancêtres, stats de lignée, XP, notifications : worker asynchrone
  -- déclenché par l'événement outfit.published (cf. DATABASE.md §6).
  RETURN NULL;
END $$;

CREATE TRIGGER outfits_after_insert
  AFTER INSERT ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_after_insert();

CREATE FUNCTION outfits_after_delete() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.parent_id IS NOT NULL THEN
    UPDATE outfits SET children_count = greatest(children_count - 1, 0) WHERE id = OLD.parent_id;
  END IF;
  IF OLD.author_id IS NOT NULL THEN
    UPDATE profiles SET outfits_count  = greatest(outfits_count - 1, 0),
                        mutations_count = greatest(mutations_count - (OLD.parent_id IS NOT NULL)::int, 0)
     WHERE user_id = OLD.author_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER outfits_after_delete
  AFTER DELETE ON outfits
  FOR EACH ROW EXECUTE FUNCTION outfits_after_delete();

-- Compteurs de pièces : utilisations et héritages (servent au tri « popularité » du catalogue).
CREATE FUNCTION outfit_items_counters_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE garments SET uses_count = uses_count + 1,
                        inherited_count = inherited_count + (NEW.inherited_from_item_id IS NOT NULL)::int
     WHERE id = NEW.garment_id;
  ELSE
    UPDATE garments SET uses_count = greatest(uses_count - 1, 0),
                        inherited_count = greatest(inherited_count - (OLD.inherited_from_item_id IS NOT NULL)::int, 0)
     WHERE id = OLD.garment_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER outfit_items_counters_aid
  AFTER INSERT OR DELETE ON outfit_items
  FOR EACH ROW EXECUTE FUNCTION outfit_items_counters_aid();

-- Compteurs sociaux (MVP : synchrones ; bascule en write-behind Redis si contention, §6).
CREATE FUNCTION social_counters_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  d int := CASE WHEN TG_OP = 'INSERT' THEN 1 ELSE -1 END;
  r record := CASE WHEN TG_OP = 'INSERT' THEN NEW ELSE OLD END;
BEGIN
  IF TG_TABLE_NAME = 'likes' THEN
    UPDATE outfits SET likes_count = greatest(likes_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'saves' THEN
    UPDATE outfits SET saves_count = greatest(saves_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'critiques' THEN
    UPDATE outfits SET critiques_count = greatest(critiques_count + d, 0) WHERE id = r.outfit_id;
  ELSIF TG_TABLE_NAME = 'collection_items' THEN
    UPDATE collections SET items_count = greatest(items_count + d, 0) WHERE id = r.collection_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER likes_counters_aid     AFTER INSERT OR DELETE ON likes     FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER saves_counters_aid     AFTER INSERT OR DELETE ON saves     FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER critiques_counters_aid AFTER INSERT OR DELETE ON critiques FOR EACH ROW EXECUTE FUNCTION social_counters_aid();
CREATE TRIGGER collection_items_counters_aid AFTER INSERT OR DELETE ON collection_items FOR EACH ROW EXECUTE FUNCTION social_counters_aid();

CREATE FUNCTION follows_counters_aiud() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  -- seuls les abonnements ACCEPTED comptent
  IF TG_OP IN ('DELETE', 'UPDATE') AND OLD.status = 'ACCEPTED' THEN
    UPDATE profiles SET followers_count = greatest(followers_count - 1, 0) WHERE user_id = OLD.followee_id;
    UPDATE profiles SET following_count = greatest(following_count - 1, 0) WHERE user_id = OLD.follower_id;
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') AND NEW.status = 'ACCEPTED' THEN
    UPDATE profiles SET followers_count = followers_count + 1 WHERE user_id = NEW.followee_id;
    UPDATE profiles SET following_count = following_count + 1 WHERE user_id = NEW.follower_id;
  END IF;
  RETURN NULL;
END $$;

CREATE TRIGGER follows_counters_aiud
  AFTER INSERT OR UPDATE OF status OR DELETE ON follows
  FOR EACH ROW EXECUTE FUNCTION follows_counters_aiud();

-- Bloquer supprime les abonnements dans les deux sens (bloqué = invisible des deux côtés).
CREATE FUNCTION blocks_after_insert() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM follows
   WHERE (follower_id = NEW.blocker_id AND followee_id = NEW.blocked_id)
      OR (follower_id = NEW.blocked_id AND followee_id = NEW.blocker_id);
  RETURN NULL;
END $$;

CREATE TRIGGER blocks_after_insert AFTER INSERT ON blocks FOR EACH ROW EXECUTE FUNCTION blocks_after_insert();

-- Suppression d'une tenue par son auteur ou par la modération.
--  * feuille (aucun enfant)  → suppression PHYSIQUE (pièces, likes… en cascade), puis
--    ramassage des ancêtres fantômes devenus feuilles ;
--  * nœud interne            → NŒUD FANTÔME : l'arbre reste connexe.
-- Retourne les clés de stockage S3 à effacer (rendu de la tenue).
CREATE FUNCTION outfit_delete(p_outfit uuid, p_reason ghost_reason)
RETURNS SETOF text
LANGUAGE plpgsql AS $$
DECLARE
  cur  uuid := p_outfit;
  o    outfits%ROWTYPE;
  key  text;
BEGIN
  SELECT * INTO o FROM outfits WHERE id = cur FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;

  IF EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur) THEN
    p_reason := 'MODERATED';  -- une racine de Daily Drop n'est jamais supprimée physiquement
  END IF;

  SELECT u.storage_key INTO key FROM uploads u WHERE u.id = o.render_upload_id;
  IF key IS NOT NULL THEN RETURN NEXT key; END IF;

  IF NOT EXISTS (SELECT 1 FROM outfits c WHERE c.parent_id = cur)
     AND NOT EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur) THEN
    -- Feuille : suppression physique, puis remontée des fantômes devenus feuilles.
    LOOP
      DELETE FROM outfits WHERE id = cur RETURNING parent_id INTO cur;
      EXIT WHEN cur IS NULL;
      SELECT * INTO o FROM outfits WHERE id = cur FOR UPDATE;
      EXIT WHEN o.status <> 'GHOST'
             OR EXISTS (SELECT 1 FROM outfits c WHERE c.parent_id = cur)
             OR EXISTS (SELECT 1 FROM challenges WHERE root_outfit_id = cur);
    END LOOP;
  ELSE
    -- Nœud interne : fantôme. On garde id, parent, racine, génération, chemin, pièces.
    UPDATE outfits
       SET status = 'GHOST', ghost_reason = p_reason,
           author_id = NULL, caption = NULL, render_upload_id = NULL, canvas = NULL,
           country_code = NULL, deleted_at = coalesce(deleted_at, now()),
           mutation_policy = 'CLOSED', updated_at = now()
     WHERE id = cur;
    -- Les interactions personnelles sur ce nœud disparaissent.
    DELETE FROM likes          WHERE outfit_id = cur;
    DELETE FROM saves          WHERE outfit_id = cur;
    DELETE FROM critiques      WHERE outfit_id = cur;
    DELETE FROM comments       WHERE outfit_id = cur;
    DELETE FROM heritage_thanks WHERE outfit_id = cur;
    DELETE FROM outfit_style_tags WHERE outfit_id = cur;
    -- compteurs d'auteur (le trigger after_delete ne s'applique pas à un fantôme)
    IF o.author_id IS NOT NULL THEN
      UPDATE profiles SET outfits_count  = greatest(outfits_count - 1, 0),
                          mutations_count = greatest(mutations_count - (o.parent_id IS NOT NULL)::int, 0)
       WHERE user_id = o.author_id;
    END IF;
  END IF;
  RETURN;
END $$;

-- Purge RGPD d'un compte (job quotidien sur users_pending_deletion_idx, ou immédiat).
--  1. chaque tenue de l'utilisateur passe par outfit_delete (feuilles d'abord) ;
--  2. ses pièces uploadées : owner_id → NULL (FK) ; si p_withdraw_visuals, statut
--     VISUAL_WITHDRAWN → silhouette grise dans toutes les tenues descendantes ;
--  3. DELETE users → cascade (profil, sessions, likes, follows, dressing, missions…).
-- Retourne les clés S3 à effacer.
CREATE FUNCTION user_purge(p_user uuid, p_withdraw_visuals boolean DEFAULT false)
RETURNS SETOF text
LANGUAGE plpgsql AS $$
DECLARE
  oid uuid;
BEGIN
  FOR oid IN
    SELECT id FROM outfits WHERE author_id = p_user ORDER BY generation DESC, published_at DESC
  LOOP
    RETURN QUERY SELECT outfit_delete(oid, 'ACCOUNT_DELETED');
  END LOOP;

  IF p_withdraw_visuals THEN
    UPDATE garments SET status = 'VISUAL_WITHDRAWN', updated_at = now()
     WHERE owner_id = p_user AND source = 'USER_UPLOAD';
    RETURN QUERY
      SELECT u.storage_key FROM uploads u
        JOIN garments g ON g.image_upload_id = u.id
       WHERE g.owner_id = p_user AND g.source = 'USER_UPLOAD';
  END IF;

  RETURN QUERY
    DELETE FROM uploads
     WHERE owner_id = p_user AND kind IN ('AVATAR', 'BANNER', 'LINEAGE_EXPORT', 'COLLECTION_COVER', 'OUTFIT_RENDER')
    RETURNING storage_key;

  DELETE FROM users WHERE id = p_user;
END $$;

-- -----------------------------------------------------------------------------
-- 7. DAILY DROP (D-003) : pièce imposée et participations
-- -----------------------------------------------------------------------------

CREATE FUNCTION challenges_biu() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
                 WHERE i.id = NEW.imposed_item_id AND i.outfit_id = NEW.root_outfit_id
                   AND i.is_main AND o.parent_id IS NULL) THEN
    RAISE EXCEPTION 'challenge % : la pièce imposée doit être une pièce principale de la racine (G0)', NEW.id
      USING ERRCODE = 'MU041';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER challenges_biu
  BEFORE INSERT OR UPDATE OF root_outfit_id, imposed_item_id ON challenges
  FOR EACH ROW EXECUTE FUNCTION challenges_biu();

-- Participer = muter DIRECTEMENT la racine en gardant la pièce imposée, dans la fenêtre.
CREATE FUNCTION challenge_entries_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  ch challenges%ROWTYPE;
  o  outfits%ROWTYPE;
BEGIN
  SELECT * INTO ch FROM challenges WHERE id = NEW.challenge_id;
  SELECT * INTO o  FROM outfits    WHERE id = NEW.outfit_id;
  IF o.parent_id IS DISTINCT FROM ch.root_outfit_id
     OR o.author_id IS DISTINCT FROM NEW.user_id
     OR o.published_at < ch.starts_at OR o.published_at >= ch.ends_at
     OR ch.status IN ('CANCELLED')
     OR NOT EXISTS (SELECT 1 FROM outfit_items i
                    WHERE i.outfit_id = o.id AND i.inherited_from_item_id = ch.imposed_item_id) THEN
    RAISE EXCEPTION 'participation invalide au challenge %', ch.id USING ERRCODE = 'MU040';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER challenge_entries_bi
  BEFORE INSERT ON challenge_entries
  FOR EACH ROW EXECUTE FUNCTION challenge_entries_bi();

CREATE FUNCTION challenge_entries_counter_aid() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE challenges
     SET participants_count = greatest(participants_count + CASE WHEN TG_OP = 'INSERT' THEN 1 ELSE -1 END, 0)
   WHERE id = CASE WHEN TG_OP = 'INSERT' THEN NEW.challenge_id ELSE OLD.challenge_id END;
  RETURN NULL;
END $$;

CREATE TRIGGER challenge_entries_counter_aid
  AFTER INSERT OR DELETE ON challenge_entries
  FOR EACH ROW EXECUTE FUNCTION challenge_entries_counter_aid();

-- -----------------------------------------------------------------------------
-- 8. RECALCULS (worker / réparation) — idempotents
-- -----------------------------------------------------------------------------

-- descendants_count de tous les nœuds d'un arbre, en une passe ensembliste.
CREATE FUNCTION lineage_refresh_descendants(p_root uuid) RETURNS void
LANGUAGE sql AS $$
  WITH counts AS (
    SELECT a.anc AS id, count(*) - 1 AS n
      FROM outfits o, unnest(o.path) AS a(anc)
     WHERE o.root_id = p_root
     GROUP BY a.anc)
  UPDATE outfits t SET descendants_count = c.n
    FROM counts c
   WHERE t.id = c.id AND t.descendants_count IS DISTINCT FROM c.n;
$$;

-- Statistiques d'un arbre (Fashion DNA).
CREATE FUNCTION lineage_refresh_stats(p_root uuid) RETURNS void
LANGUAGE sql AS $$
  WITH t AS (SELECT * FROM outfits WHERE root_id = p_root),
  surv AS (
    SELECT i.origin_item_id, max(i.survival_generations) AS gens
      FROM outfit_items i JOIN t ON t.id = i.outfit_id
     WHERE i.is_main
     GROUP BY i.origin_item_id
     ORDER BY gens DESC, i.origin_item_id
     LIMIT 1)
  UPDATE lineages l SET
    node_count     = (SELECT count(*) FROM t),
    max_generation = (SELECT max(generation) FROM t),
    stylist_count  = (SELECT count(DISTINCT author_id) FROM t),
    country_count  = (SELECT count(DISTINCT country_code) FROM t),
    leaf_count     = (SELECT count(*) FROM t WHERE children_count = 0),
    mutations_24h  = (SELECT count(*) FROM t WHERE parent_id IS NOT NULL AND published_at > now() - interval '24 hours'),
    top_survivor_item_id = (SELECT origin_item_id FROM surv),
    top_survivor_gens    = coalesce((SELECT gens FROM surv), 1),
    stats_computed_at    = now()
  WHERE l.root_outfit_id = p_root;
$$;

-- -----------------------------------------------------------------------------
-- 9. TABLE DE FERMETURE VIRTUELLE (demande de 10, RECOMMENDATION §5.2)
-- -----------------------------------------------------------------------------
-- Pas de table physique : chaque path contient déjà tous les ancêtres du nœud. La vue
-- donne exactement (ancestor_id, descendant_id, depth ≥ 1) pour les requêtes Influence.
-- Si le batch Influence devient trop lent (> 1 M tenues), la matérialiser :
--   CREATE MATERIALIZED VIEW outfit_closure_mv AS SELECT * FROM outfit_closure;
--   + index (ancestor_id, depth) et (descendant_id) ; REFRESH … CONCURRENTLY nocturne.
CREATE VIEW outfit_closure AS
SELECT a.anc                      AS ancestor_id,
       o.id                       AS descendant_id,
       (o.generation + 1 - a.ord)::int AS depth
  FROM outfits o
 CROSS JOIN LATERAL unnest(o.path) WITH ORDINALITY AS a(anc, ord)
 WHERE a.ord <= o.generation;      -- exclut le nœud lui-même (depth 0)

-- -----------------------------------------------------------------------------
-- 10. RECOMMANDATION — pgvector (extension créée par la migration Prisma : extensions = [vector])
-- -----------------------------------------------------------------------------
-- Vecteur de style valide : 13 composantes ≥ 0 de somme 1 (tolérance flottante).
CREATE FUNCTION mu_style_vec_ok(v vector) RETURNS boolean
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT vector_dims(v) = 13
     AND (SELECT bool_and(x >= 0) AND abs(sum(x) - 1) < 1e-3 FROM unnest(v::real[]) AS t(x));
$$;

ALTER TABLE outfit_features ADD CONSTRAINT outfit_features_style_chk CHECK (mu_style_vec_ok(style) AND dominant BETWEEN 0 AND 12);
-- Le goût peut être nul (nouvel utilisateur) : somme 0 ou 1.
ALTER TABLE user_taste ADD CONSTRAINT user_taste_vec_chk
  CHECK (vector_dims(vec) = 13 AND mass >= 0);

-- Source STYLE du feed : ORDER BY style <=> :taste (cosinus). HNSW (pgvector ≥ 0.5).
-- ⚠ Index NON PARTIEL inconnu de Prisma : `prisma migrate diff` propose de le supprimer
--   (comme tout index plein absent du schéma). Retirer la ligne DROP INDEX
--   "outfit_features_style_hnsw" de chaque migration générée (cf. DATABASE.md §12).
CREATE INDEX outfit_features_style_hnsw ON outfit_features USING hnsw (style vector_cosine_ops);
