-- D-015 : la pièce imposée peut survivre au-delà de G1. On vérifie l'arbre,
-- la composition réelle et la fenêtre de publication, indépendamment du client.
CREATE OR REPLACE FUNCTION challenge_entries_bi() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  ch challenges%ROWTYPE;
  o  outfits%ROWTYPE;
BEGIN
  SELECT * INTO ch FROM challenges WHERE id = NEW.challenge_id FOR UPDATE;
  SELECT * INTO o FROM outfits WHERE id = NEW.outfit_id;
  IF o.author_id IS DISTINCT FROM NEW.user_id
     OR o.published_at < ch.starts_at OR o.published_at >= ch.ends_at
     OR ch.status <> 'LIVE'
     OR o.status <> 'PUBLISHED' OR o.deleted_at IS NOT NULL
     OR o.root_id IS DISTINCT FROM ch.root_outfit_id OR o.parent_id IS NULL
     OR NOT EXISTS (
       SELECT 1 FROM outfit_items i JOIN outfit_items imposed ON imposed.id = ch.imposed_item_id
       WHERE i.outfit_id = o.id AND i.garment_id = imposed.garment_id
         AND (ch.kind = 'DAILY_DROP' OR i.inherited_from_item_id = imposed.id)
     ) THEN
    RAISE EXCEPTION 'participation invalide au challenge %', ch.id USING ERRCODE = 'MU040';
  END IF;
  RETURN NEW;
END $$;

INSERT INTO mission_definitions (id, code, period, title_fr, title_en, xp_reward, criteria)
VALUES (gen_random_uuid(), 'premiere-creation', 'DAILY', 'Publie une nouvelle tenue ou une mutation',
        'Publish a new outfit or mutation', 40, '{"event":"PUBLISH","count":1}')
ON CONFLICT (code) DO NOTHING;

INSERT INTO achievements (id, code, name_fr, name_en, description_fr, description_en, criteria, sort_order)
VALUES
 (gen_random_uuid(), 'premier-look', 'Premier look', 'First look', 'Publier sa première tenue.', 'Publish your first outfit.', '{"event":"FIRST_PUBLISH"}', 1),
 (gen_random_uuid(), 'premiere-mutation', 'Première mutation', 'First mutation', 'Transmettre une pièce à une nouvelle génération.', 'Pass a piece on to a new generation.', '{"event":"PUBLISH_MUTATION"}', 2),
 (gen_random_uuid(), 'premier-drop', 'Premier Drop', 'First Drop', 'Participer à un Daily Drop.', 'Join a Daily Drop.', '{"event":"DAILY_DROP"}', 3)
ON CONFLICT (code) DO NOTHING;
