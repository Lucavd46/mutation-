-- B-047 : deux abonnements croisés (A suit B, B suit A) verrouillaient les deux profils en ordre inverse.
-- Les profils sont maintenant verrouillés par id croissant avant toute mise à jour des compteurs.
CREATE OR REPLACE FUNCTION follows_counters_aiud() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  pair uuid[] := CASE WHEN TG_OP = 'DELETE' THEN ARRAY[OLD.follower_id, OLD.followee_id] ELSE ARRAY[NEW.follower_id, NEW.followee_id] END;
BEGIN
  PERFORM 1 FROM profiles WHERE user_id = ANY(pair) ORDER BY user_id FOR NO KEY UPDATE;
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

-- Lu à chaque affichage d'une photo importée et à la suppression d'un fichier (ON DELETE SET NULL).
CREATE INDEX "garments_image_upload_id_idx" ON "garments"("image_upload_id");
