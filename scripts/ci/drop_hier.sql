-- Base de test uniquement (émulateur en CI, essais locaux) : un Drop terminé la veille, pour voir la carte « Hier ».
-- Il est monté sur la plus longue vie de pièce des données de démonstration, plus anciennes : sa fenêtre est donc
-- élargie. Une participation par personne ; les contrôles de la base restent actifs.
DO $$
DECLARE drop_id uuid := gen_random_uuid(); piece uuid; root uuid;
BEGIN
  SELECT i.origin_item_id, o.root_id INTO STRICT piece, root
    FROM outfit_items i
    JOIN outfits o ON o.id = i.outfit_id
    JOIN outfit_items origin ON origin.id = i.origin_item_id AND origin.outfit_id = o.root_id
   WHERE o.is_demo ORDER BY i.survival_generations DESC, i.id LIMIT 1;
  INSERT INTO challenges (id, kind, market, timezone, drop_date, title, starts_at, ends_at, status, root_outfit_id, imposed_item_id)
  SELECT drop_id, 'DAILY_DROP', 'FR', 'Europe/Paris', (now() AT TIME ZONE 'Europe/Paris' - interval '43 hours')::date,
         left(g.name, 80), (SELECT published_at FROM outfits WHERE id = root), now() - interval '2 hours', 'LIVE', root, piece
    FROM outfit_items i JOIN garments g ON g.id = i.garment_id WHERE i.id = piece;
  INSERT INTO challenge_entries (challenge_id, user_id, outfit_id)
  SELECT DISTINCT ON (o.author_id) drop_id, o.author_id, o.id
    FROM outfit_items i JOIN outfits o ON o.id = i.outfit_id
   WHERE i.origin_item_id = piece AND o.parent_id IS NOT NULL AND o.author_id IS NOT NULL AND o.status = 'PUBLISHED'
   ORDER BY o.author_id, o.generation DESC;
  UPDATE challenges SET status = 'CLOSED' WHERE id = drop_id;
END $$;
