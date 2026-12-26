-- pg_restore charge les données avec un search_path vide : la contrainte outfit_features_style_chk appelait alors
-- vector_dims() sans la trouver, et la base devenait impossible à restaurer dès la première ligne d'outfit_features.
ALTER FUNCTION mu_style_vec_ok(vector) SET search_path = public, pg_temp;
