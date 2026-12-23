# Crédits photo — pièces détourées

Sauf les trois photos de Wikimedia Commons identifiées dans le tableau, les photos viennent du **Clothing dataset** (Alexey Grigorev et contributeurs), publié sous licence **CC0 1.0 Universal** (domaine public : usage commercial et modification autorisés, attribution non obligatoire mais faite ici).

- Source : https://github.com/alexeygrigorev/clothing-dataset (fichier `images/<uuid>.jpg`, classes dans `images.csv`)
- Licence : https://creativecommons.org/publicdomain/zero/1.0/
- Modifications pour MUTATION : détourage automatique (rembg ou exécution ONNX directe, modèles `birefnet-general-lite` ou `isnet-general-use`, licences MIT/Apache ; **pas** BRIA RMBG), recadrage carré 800×800 pièce centrée ~86 %, nettoyage des bords, WebP qualité 82 ; retouches manuelles listées ci-dessous.
- Règle D-005 : chaque photo a été inspectée ; aucune marque, logo ni texte de marque visible. Les éventuelles retouches sont détaillées dans le tableau.
- Données de démonstration : ces pièces sont génériques et fictives (is_demo).

| id de pièce | fichier | fichier source (dataset) | classe source | auteur | licence | retouches |
|---|---|---|---|---|---|---|
| `baggy_black` | `baggy_black.webp` | `images/b753b0b3-2a6b-4061-8a33-eee3a132a35d.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `baggy_cream` | `baggy_cream.webp` | `images/f03266af-e2ee-4fb5-823f-38e238daa944.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `beanie_navy` | `beanie_navy.webp` | `images/70a61a27-9d6b-449a-b4b0-826da05ce2a7.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `bomber_orange` | `bomber_orange.webp` | `images/56669566-8bd7-43ff-bf0a-e9790bb38007.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `boot_black` | `boot_black.webp` | `images/973dc4ec-5548-49aa-9c42-718291432a3c.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `cap_5panel_black` | `cap_5panel_black.webp` | `images/d73e9175-6c59-4142-839f-56529ab4f441.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | logo brodé effacé, teinte désaturée |
| `cargo_beige` | `cargo_beige.webp` | `images/661fff77-f427-4963-8d3a-2783343c547c.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | même photo que `cargo_olive`, recolorée beige sable (texture conservée), miettes de cordon effacées |
| `cargo_olive` | `cargo_olive.webp` | `images/661fff77-f427-4963-8d3a-2783343c547c.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | recoloré olive (reflet rouge du drap supprimé), image en miroir, miettes de cordon effacées |
| `chunky_grey` | `chunky_grey.webp` | `images/84450c41-da8a-41e2-a0c0-67ec0363cf9f.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | teinte désaturée |
| `coat_wool_grey` | `coat_wool_grey.webp` | `images/bf0a5434-a9ee-4f3e-83ea-139fb18d733c.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette effacée, teinte ramenée au gris anthracite |
| `derby_brown` | `derby_brown.webp` | `images/110dcf71-51c7-4b18-9a45-5d3dc1fef6d8.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette de semelle effacée |
| `hoodie_black_zip` | `hoodie_black_zip.webp` | `images/efbc5815-d1d4-4d85-8df2-9d9caae4300b.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `hoodie_grey` | `hoodie_grey.webp` | `images/a8319ee8-8a4f-4df0-9598-3a687a018494.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | cintre effacé |
| `jacket_denim_light` | `jacket_denim_light.webp` | `images/c14d5954-a90e-40a0-9412-5e70c4bbef8f.jpg` | Blazer | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `jacket_workwear_blue` | `jacket_workwear_blue.webp` | `images/cb24db34-d06c-4671-89a7-7f5e5eee7cdc.jpg` | Blazer | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette de col effacée |
| `jeans_baggy_raw` | `jeans_baggy_raw.webp` | `images/8e6e5d4e-308c-4c92-9c35-cb87618ec370.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `jeans_carpenter` | `jeans_carpenter.webp` | `images/e902f123-8651-4b58-ba92-be8bd9663cfc.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `jeans_lowrise_light` | `jeans_lowrise_light.webp` | `images/3d7484b1-69da-4e8d-924b-34dba9083e73.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `jeans_straight_black` | `jeans_straight_black.webp` | `images/4125a2d5-d084-4bde-94ce-819f7f39185f.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `jersey_green_vintage` | `jersey_green_vintage.webp` | `images/a59f077d-a9f6-4da0-af7c-ff619cdbf8d7.jpg` | Polo | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | logo poitrine + étiquette de col effacés |
| `jersey_red_retro` | `jersey_red_retro.webp` | `images/74185c7d-a597-411e-925e-79eccb61676e.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | logo poitrine, étiquette et cintre effacés |
| `jogger_grey` | `jogger_grey.webp` | `images/9b4aa622-dab1-4d43-abc5-e736e0f600fc.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `knit_jacquard_brown` | `knit_jacquard_brown.webp` | `images/9ed46a0d-2b44-4594-a0ee-7323c6d87919.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `knit_mohair_cream` | `knit_mohair_cream.webp` | `images/1267fb67-35a0-4eda-965e-c13669cc868a.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette de col effacée |
| `lowtop_white` | `lowtop_white.webp` | `images/562fcdc1-cda7-40cd-bb7b-9b2c908d0931.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | teinte désaturée |
| `parka_khaki` | `parka_khaki.webp` | `images/c1901afc-1b9b-46ea-b7c3-aec0f2e11833.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `puffer_black` | `puffer_black.webp` | `images/d039bfd4-d924-4d83-9d8a-b15595e0080a.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | cintre effacé |
| `runner_silver` | `runner_silver.webp` | `images/189a94de-6df7-4723-993c-c0c4054f1624.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `short_cargo_khaki` | `short_cargo_khaki.webp` | `images/02fc081e-5598-424e-9ab7-fc92eba1cda3.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `short_mesh_black` | `short_mesh_black.webp` | `images/eaebcbd6-c54d-435e-a679-13ca18e96e4c.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `tee_print_white` | `tee_print_white.webp` | `images/2aff1c58-d4af-4ac4-ac69-7714e4150be3.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | teinte désaturée |
| `tee_stripe` | `tee_stripe.webp` | `images/0354015d-9ed3-4175-9f85-dd5725dce0e1.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `tee_white_heavy` | `tee_white_heavy.webp` | `images/a40ef6c1-29e9-4a54-8f3b-01589d1092ba.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette de col effacée |
| `trackpant_black` | `trackpant_black.webp` | `images/93a6f341-bdd7-4feb-88b6-8de1512ba7df.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | — |
| `windbreaker_black` | `windbreaker_black.webp` | `images/fadba78e-7dc2-497a-aac9-ec8dbd5545ec.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | étiquette de col et cintre effacés |
| `cap_red` | `cap_red.webp` | `images/1febd681-151b-4c8c-baff-ddc52d16c6c0.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | logo brodé effacé (remplissage par diffusion), rouge désaturé et assombri (« délavé ») |
| `beanie_red` | `beanie_red.webp` | `images/6bf2943b-8632-4133-8072-2f5106d09aa9.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | bonnet côtelé blanc recoloré en rouge (luminance et côtes conservées) |
| `cargo_tech_grey` | `cargo_tech_grey.webp` | `images/661fff77-f427-4963-8d3a-2783343c547c.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | même photo que `cargo_olive`/`cargo_beige`, recolorée gris acier (texture conservée), miroir ; pièce proche (pas de zips étanches ni genoux articulés) |
| `jersey_stripe_blue` | `jersey_stripe_blue.webp` | `images/a40ef6c1-29e9-4a54-8f3b-01589d1092ba.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | même photo que `tee_white_heavy` (t-shirt blanc col V) : rayures verticales bleu ciel ajoutées par multiplication de la luminance (plis et grain conservés) ; pas de liseré marine au col |
| `tee_babytee_silver` | `tee_babytee_silver.webp` | `images/0e9dc3b7-f9de-4bc0-8ec1-8f442b4dcba4.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | t-shirt ajusté blanc ; étiquette de col (marque) et taches effacées, rendu argent métallisé (courbe de contraste + reflets spéculaires sur la luminance d’origine) |
| `skate_black` | `skate_black.webp` | `images/dc0d9ba1-165e-46d8-bdb1-fba1d753ead8.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | marquage de semelle intérieure effacé, image désaturée (lacets dorés → argent/gris) ; pièce proche : cuir perforé noir et semelle blanche (pas du daim) |
| `jacket_varsity` | `jacket_varsity.webp` | `images/ed518faf-4e7a-4b38-90c6-18164211f952.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | écusson brodé à texte et logo, étiquette d’ourlet et cintre effacés ; pièce proche : blouson matelassé noir à bord-côtes rayés noir/écru (pas de manches écru ni de lettre M) |
| `glasses_shield` | `glasses_shield.webp` | [File:Anteojos_de_sol1.JPG](https://commons.wikimedia.org/wiki/File:Anteojos_de_sol1.JPG) (Wikimedia Commons) | Commons | Irisfz | Domaine public | reflet miroir irisé bleu-violet ajouté sur les verres (fondu « écran » + reflets) ; aucune marque visible |
| `trail_khaki` | `trail_khaki.webp` | `images/6911b9c4-e3f6-4ff0-9451-610dce3c6ebf.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | logos de languette effacés ; recoloré : mesh gris → kaki, empiècements orange → noir (cage et col), texture conservée |
| `glasses_oval_tint` | `glasses_oval_tint.webp` | [File:Sunglasses with dark blue lenses, England, 1860-1900 Wellcome L0059062.jpg](https://commons.wikimedia.org/wiki/File:Sunglasses_with_dark_blue_lenses,_England,_1860-1900_Wellcome_L0059062.jpg) (Wikimedia Commons) | Commons | Science Museum, London (Wellcome Collection) | CC BY 4.0 | numéro d’inventaire écrit sur le verre effacé ; verres bleus recolorés rose fumé (dégradé et reflets conservés), verres rendus légèrement translucides |
| `backpack_black` | `backpack_black.webp` | [File:3100122-7000-Ascender_13_black-D-00.tif](https://commons.wikimedia.org/wiki/File:3100122-7000-Ascender_13_black-D-00.tif) (Wikimedia Commons) | Commons | Jassebosse | CC BY-SA 4.0 (version modifiée partagée sous la même licence) | logo et nom de marque effacés (remplissage par diffusion), recoloré noir mat (texture ripstop conservée) ; pièce proche : sac à dos technique (pas de rabat roll-top) |
| `hoodie_white_fleece` | `hoodie_white_fleece.webp` | `images/3975a9b1-ef23-4688-95f8-3500c1850c1b.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `hoodie_mint` | `hoodie_mint.webp` | `images/f9870e0c-7906-4c63-87fe-fc12b8cd8d38.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `hoodie_pastel` | `hoodie_pastel.webp` | `images/93b4efc3-7c1b-4b4d-898f-a10106e39a67.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `hoodie_plum` | `hoodie_plum.webp` | `images/4f92ab1e-87fb-4d81-b3fe-469d1630f3df.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `hoodie_blue_marl` | `hoodie_blue_marl.webp` | `images/d5964c78-8b77-4622-80f3-66e0c6c5e90e.jpg` | Hoodie | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `puffer_blue_light` | `puffer_blue_light.webp` | `images/2057e208-3431-4fc7-91e6-b1b5dee502fb.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_stars` | `short_stars.webp` | `images/6a8c7882-05af-49d4-9db7-cc50782b77f7.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_track_pink` | `short_track_pink.webp` | `images/268d1b4b-4700-4468-aa52-eacf32a3e2bd.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_denim_ice` | `short_denim_ice.webp` | `images/bf67fd60-a8ce-431e-949a-0d841957de4f.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_cuffed_indigo` | `short_cuffed_indigo.webp` | `images/be4e12cd-1a81-4ddb-93f3-5f29a24b7eb6.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_plaid_navy` | `short_plaid_navy.webp` | `images/d619091d-fc8d-4730-9f3c-2a042e876272.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_belt_sage` | `short_belt_sage.webp` | `images/09918182-4fc3-4b92-9221-f895fba13e83.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_denim_stone` | `short_denim_stone.webp` | `images/f996759a-f3ae-4faa-9829-48b21c4914fe.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_chino_blue` | `short_chino_blue.webp` | `images/6a43a320-606e-40d4-ad6c-1f93ad0bbca7.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jacket_ivory_trim` | `jacket_ivory_trim.webp` | `images/f90b7ea7-3288-410c-b577-4c21f01f31d3.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `parka_black_hood` | `parka_black_hood.webp` | `images/2bf88e34-cc8b-48fd-85d5-9632f21e79f0.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `vest_quilted_navy` | `vest_quilted_navy.webp` | `images/01e42413-5514-46d0-8e44-8060d5410dee.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_denim_frayed` | `short_denim_frayed.webp` | `images/777c856d-c9ca-4ffb-b4e9-8dbee17ceba7.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_palm` | `short_palm.webp` | `images/3e203f7a-5b90-4b27-9303-a5634a80f015.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_black_frayed` | `short_black_frayed.webp` | `images/6075b4a5-5b1a-4ce0-aea0-9dbfbca7c35c.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_check_blue` | `short_check_blue.webp` | `images/6eb9a1b8-8dca-495c-b05c-271e1b4a395c.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_oxblood` | `short_oxblood.webp` | `images/eacba3b9-6dd3-43bf-8596-4ae5991db26e.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `short_ecru_high` | `short_ecru_high.webp` | `images/028223d5-e408-4b02-b1a1-2cc641fb9500.jpg` | Shorts | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `knit_sand_roll` | `knit_sand_roll.webp` | `images/9e19f45b-b7d4-4988-948b-0bcda7d83df7.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `knit_navy_textured` | `knit_navy_textured.webp` | `images/2153199f-0a48-4334-bb12-51e07486b5c0.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `knit_v_blue` | `knit_v_blue.webp` | `images/82fb6d56-3878-40db-a274-2b4ed916a115.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `knit_pink_stripe` | `knit_pink_stripe.webp` | `images/19c31480-4d55-472e-ae52-a2df4e33c7ea.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `knit_cocoa_stripe` | `knit_cocoa_stripe.webp` | `images/ea1a27dd-f340-4f24-ba49-4ec1ef5d20ee.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `blouson_brun_fonce_zippe` | `blouson_brun_fonce_zippe.webp` | `images/43ac2647-95bc-4174-b9c1-0518a5024ed2.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `parka_vert_menthe_a_sangles` | `parka_vert_menthe_a_sangles.webp` | `images/21c78c7e-a927-49ea-94d4-9ceeaa847bb2.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `coupe_vent_gris_ardoise_a_capuche` | `coupe_vent_gris_ardoise_a_capuche.webp` | `images/807b9422-ae64-45ae-8dba-4a5dcda68bbc.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `veste_a_capuche_bleu_acier` | `veste_a_capuche_bleu_acier.webp` | `images/2026abeb-26d8-4607-93a3-cd1cdf850616.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `manteau_gris_a_col_noir` | `manteau_gris_a_col_noir.webp` | `images/3d7a04ef-f6c9-4461-9db2-b2c87b3aa481.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `parka_marine_a_liseres_blancs` | `parka_marine_a_liseres_blancs.webp` | `images/cf6ceded-4904-4ffd-959e-bcd83ccb26f5.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `doudoune_jaune_pastel_a_capuche` | `doudoune_jaune_pastel_a_capuche.webp` | `images/c1a6e7af-4bad-425a-b7b7-caca5b6a35dd.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `impermeable_ivoire_a_boutons_noirs` | `impermeable_ivoire_a_boutons_noirs.webp` | `images/60923f19-292b-4523-a5ac-48339d155a0d.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `doudoune_longue_vieux_rose` | `doudoune_longue_vieux_rose.webp` | `images/fab99089-ea1a-4380-988a-e700bbe73d42.jpg` | Outwear | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_en_maille_rouille` | `pull_en_maille_rouille.webp` | `images/8f6822c3-862b-4126-9a35-585569aec240.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_anthracite_a_col_boutonne` | `pull_anthracite_a_col_boutonne.webp` | `images/bfb072bd-4378-47d5-ad94-e11e367fbdd0.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_fin_bordeaux` | `pull_fin_bordeaux.webp` | `images/5ea28e5a-f527-4954-b17c-a129b64e3f77.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_raye_rose_et_bleu_nuit` | `pull_raye_rose_et_bleu_nuit.webp` | `images/36b4e957-021d-4a48-aaea-25dff54e162c.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_rouge_orange_a_col_fendu` | `pull_rouge_orange_a_col_fendu.webp` | `images/f74442f0-8a20-4b29-9221-38e11365ecb3.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `cardigan_boutonne_gris_chine` | `cardigan_boutonne_gris_chine.webp` | `images/a36dc7ad-29ab-4c1f-9701-45143aeb5424.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `gilet_court_ecru_en_maille` | `gilet_court_ecru_en_maille.webp` | `images/7965e4d8-6324-4898-a977-eb9a95b974b4.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_torsade_taupe_a_col_roule` | `pull_torsade_taupe_a_col_roule.webp` | `images/1468e9b6-1856-4cfa-aefd-3bfc3e59d4e3.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `sweat_kaki_a_col_zippe` | `sweat_kaki_a_col_zippe.webp` | `images/4a4cb8eb-0b97-45c3-99cd-b777f94441bc.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_ecru_a_losanges_et_col_montant` | `pull_ecru_a_losanges_et_col_montant.webp` | `images/80c77dd2-8dfb-4674-9c83-aa36f86c6794.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_chine_a_empiecements_marine` | `pull_chine_a_empiecements_marine.webp` | `images/fc2c397f-29cb-4524-b797-5bda35da7d18.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `veste_polaire_rouge_vif` | `veste_polaire_rouge_vif.webp` | `images/6d89acf9-e8b0-4231-9915-2854adb7a223.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pull_cotele_caramel` | `pull_cotele_caramel.webp` | `images/c4c88f65-413e-4e4d-95ce-d8b7670b6d5f.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `col_roule_prune_fonce` | `col_roule_prune_fonce.webp` | `images/d7fabb42-59eb-4562-967e-c86d8ec13cbd.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_gris_a_col_fendu` | `t_shirt_gris_a_col_fendu.webp` | `images/c48fc650-4264-49bf-94f3-bdfe5bb58645.jpg` | Longsleeve | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_noir_en_maille_oblique` | `bonnet_noir_en_maille_oblique.webp` | `images/b6899eaa-fe32-4547-9217-05bbcb09c217.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_bleu_chine_a_torsades` | `bonnet_bleu_chine_a_torsades.webp` | `images/7cd2e634-94bf-43f8-a95b-a840e7f79bf1.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_jacquard_ecru_et_noir` | `bonnet_jacquard_ecru_et_noir.webp` | `images/755595ad-51a0-419f-b132-b412c2523ae4.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_gris_a_motifs_losanges` | `bonnet_gris_a_motifs_losanges.webp` | `images/2c3533f9-2998-4c22-aa81-d0e519cc6669.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_nordique_a_pompon_noir` | `bonnet_nordique_a_pompon_noir.webp` | `images/f4b03f97-5700-41cc-9479-35384ab60a2a.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_court_anthracite_a_revers` | `bonnet_court_anthracite_a_revers.webp` | `images/7ed099ea-7a28-4b95-97a5-aac86e19cdbd.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bob_a_fleurs_bleu_encre` | `bob_a_fleurs_bleu_encre.webp` | `images/87494101-57aa-4ef2-80d5-58d390ec72db.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `chapeau_creme_a_ruban_noir` | `chapeau_creme_a_ruban_noir.webp` | `images/a47cd387-993a-4e23-b8a8-259d036cf37b.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_souple_beige_chine` | `casquette_souple_beige_chine.webp` | `images/7b4ca4a5-fd04-4a96-9f40-1a982ff6cb8b.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_unie_vieux_rose` | `casquette_unie_vieux_rose.webp` | `images/1aac00cd-b42a-40f1-a82a-dcc44a0879d4.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_cotele_gris_perle` | `bonnet_cotele_gris_perle.webp` | `images/a2b1af1e-dc4a-4e74-b7ae-3290dbe564d9.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_noir_a_bande_segmentee` | `bonnet_noir_a_bande_segmentee.webp` | `images/a2269708-5c90-4c6c-8f1a-f75d99280f5a.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_noir_a_fines_rayures_grises` | `bonnet_noir_a_fines_rayures_grises.webp` | `images/d7c07f9f-8362-4abc-92aa-193221a7db5b.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_delavee_prune` | `casquette_delavee_prune.webp` | `images/98daa3f5-8a8b-43ad-b7df-b7f63dfb7c04.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_en_crochet_turquoise` | `bonnet_en_crochet_turquoise.webp` | `images/51f52902-2209-4e89-a0a5-0b8d01572d28.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `chapeau_ivoire_a_bord_large` | `chapeau_ivoire_a_bord_large.webp` | `images/4ac3d6f0-a7e6-4197-899f-d3a65ae1ba7d.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_metallisee_graphite` | `casquette_metallisee_graphite.webp` | `images/29c2d4f8-f682-4995-919b-2ce2a9a64c1d.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_noire_a_eclats_fluo` | `casquette_noire_a_eclats_fluo.webp` | `images/be33ec4c-a7d8-4a8a-a15f-e2d5c993decb.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_leopard_gris_et_noir` | `casquette_leopard_gris_et_noir.webp` | `images/aae17fcd-a7c4-462a-8006-e0e935d34b3c.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `casquette_a_visiere_geometrique` | `casquette_a_visiere_geometrique.webp` | `images/d8283d6d-3b5b-499c-94ef-4a84407a9d3c.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_bleu_brume_a_grosses_torsades` | `bonnet_bleu_brume_a_grosses_torsades.webp` | `images/70b7155d-0a71-4d47-a270-29be523d8800.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_chine_cafe_et_creme` | `bonnet_chine_cafe_et_creme.webp` | `images/bcc1aec3-9913-4a2d-b6a0-8f4d97e58b0c.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_noir_graine_a_revers_fourre` | `bonnet_noir_graine_a_revers_fourre.webp` | `images/8fe26978-c2a1-4934-9842-500ae34855a7.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bonnet_cotele_gris_sauge_a_revers` | `bonnet_cotele_gris_sauge_a_revers.webp` | `images/c09d1e27-97cf-4d81-b156-ab5226966875.jpg` | Hat | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_bleu_ciel_a_ourlets_bruts` | `jean_bleu_ciel_a_ourlets_bruts.webp` | `images/97074b7f-706a-4c17-b875-bd9baa5bed0e.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `legging_chine_brun_a_taille_haute` | `legging_chine_brun_a_taille_haute.webp` | `images/9a858530-6e0d-4bf0-8900-42055c64ddaf.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_brut_a_revers_uses` | `jean_brut_a_revers_uses.webp` | `images/c905b7cc-a17a-4c75-b451-87292b51f73a.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_delave_bleu_givre` | `jean_delave_bleu_givre.webp` | `images/afc40786-a90b-48ed-a78f-dfb8833d065d.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_ajuste_bleu_nuit` | `jean_ajuste_bleu_nuit.webp` | `images/4e6276b7-564c-4a32-9218-13cfc9148263.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_noir_delave_a_zips` | `jean_noir_delave_a_zips.webp` | `images/f50f1ab8-e2b4-4f80-9f83-8cb97b51fdea.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_tartan_rose_et_violet` | `pantalon_tartan_rose_et_violet.webp` | `images/ba9cd233-fff5-44f2-8569-b6ba0667d6a9.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_bleu_patine_aux_genoux` | `jean_bleu_patine_aux_genoux.webp` | `images/1faab1ac-d8d4-4711-adbb-7812d7513d41.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_large_rouge_a_cordon` | `pantalon_large_rouge_a_cordon.webp` | `images/119518b0-abfc-49a1-88dc-016f2dbd17ff.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jogging_noir_sans_motif` | `jogging_noir_sans_motif.webp` | `images/889779d4-3902-45f7-9187-8001a6cf2cfc.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_gris_clair_a_rivets` | `pantalon_gris_clair_a_rivets.webp` | `images/e360d7df-90fc-4de0-bc17-e8924cbe7222.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_vert_menthe_a_lacage` | `pantalon_vert_menthe_a_lacage.webp` | `images/0c99f0b4-3a0d-4d24-bfdd-e9e98914892c.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `legging_bleu_a_micro_motifs` | `legging_bleu_a_micro_motifs.webp` | `images/f77bacce-2972-4b66-9abb-7ae7f7b44e53.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_brut_bleu_petrole` | `jean_brut_bleu_petrole.webp` | `images/aba9306d-e0dc-4717-915c-345ad637c4db.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_bleu_clair_classique` | `jean_bleu_clair_classique.webp` | `images/16f2e166-c38a-4171-a5b2-e9f5c55fafc3.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jogging_sable_a_cordon_blanc` | `jogging_sable_a_cordon_blanc.webp` | `images/79e3574b-361d-4c3a-b311-85c4ee1e784b.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_de_sport_noir_droit` | `pantalon_de_sport_noir_droit.webp` | `images/6df15f1e-3e78-4bb3-b43a-a9d32b9b3ec9.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_noir_encre_pres_du_corps` | `jean_noir_encre_pres_du_corps.webp` | `images/ee1376ab-f0e2-488e-ae2a-1154b070a500.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_bleu_a_poches_contrastees` | `jean_bleu_a_poches_contrastees.webp` | `images/549efe03-629e-4620-9fe2-4ed3a9d856fd.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_evase_a_rayures_verticales` | `jean_evase_a_rayures_verticales.webp` | `images/0982f691-f2ce-469b-b81e-6842b914632c.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jogging_bouffant_bleu_nuit` | `jogging_bouffant_bleu_nuit.webp` | `images/bf07c908-95fc-4525-99b7-a3e9c32df978.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_mauve_a_ourlets_effiloches` | `pantalon_mauve_a_ourlets_effiloches.webp` | `images/82cc97d5-b719-4a00-b6d6-e7dfead3dd75.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_bleu_acier_a_jambes_larges` | `pantalon_bleu_acier_a_jambes_larges.webp` | `images/36851ced-845f-467e-9e75-cc414246368f.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_ivoire_droit` | `pantalon_ivoire_droit.webp` | `images/735b2cb6-8cd8-4103-8e8e-85888a6acb71.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_gris_perle_delave` | `jean_gris_perle_delave.webp` | `images/6e70492a-b2c9-4fcd-8bd4-5395af5a9e26.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_noir_a_double_boutonnage` | `pantalon_noir_a_double_boutonnage.webp` | `images/aaece34a-d076-45ab-84b9-78519297ce5a.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `legging_gris_a_rayures_fines` | `legging_gris_a_rayures_fines.webp` | `images/f7928953-1be4-4935-9cf6-1e70ceb7035d.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_sombre_a_delavage_vintage` | `jean_sombre_a_delavage_vintage.webp` | `images/78ddd6f1-8d25-4e0b-b2d7-b28d55c77fe0.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_noir_a_bouton_contraste` | `pantalon_noir_a_bouton_contraste.webp` | `images/3c52fa33-4159-4d48-a86c-0e7c6629f251.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_large_bleu_ardoise` | `pantalon_large_bleu_ardoise.webp` | `images/7ae2d3c3-5198-4f12-bc1c-e164364e3b5a.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_ample_bleu_lagon` | `pantalon_ample_bleu_lagon.webp` | `images/68ff2e07-5cee-42f1-a727-2c7d0b1912bd.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_stretch_noir_fusele` | `pantalon_stretch_noir_fusele.webp` | `images/f5c71807-a74b-422f-b551-6ca6a1197a57.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_skinny_bleu_intense` | `jean_skinny_bleu_intense.webp` | `images/2126322b-b4eb-4410-988a-9261155c017a.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_ample_a_carreaux_rouges` | `pantalon_ample_a_carreaux_rouges.webp` | `images/5e295abe-46f4-4684-95f0-b9740ce3f059.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `chino_sable_a_revers_et_ceinture` | `chino_sable_a_revers_et_ceinture.webp` | `images/dca6b87d-6ab6-4e71-9573-fc1a7831d38d.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_indigo_coupe_droite` | `jean_indigo_coupe_droite.webp` | `images/cd23d1f5-2066-44e5-b2f2-77ab284320a5.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `pantalon_ecru_ample_et_court` | `pantalon_ecru_ample_et_court.webp` | `images/aea051a0-8a6f-4f02-9567-2acf4f1e7bff.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_slim_noir_carbone` | `jean_slim_noir_carbone.webp` | `images/471f46a6-09d5-48c1-a9ea-83617c1fc294.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jogging_vert_foret_a_cordon` | `jogging_vert_foret_a_cordon.webp` | `images/b23375c8-fe67-4390-b770-444bf8eb83b4.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `legging_bleu_nuit` | `legging_bleu_nuit.webp` | `images/501e6c1c-4bbb-46b7-8d95-edbeb901826d.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `jean_destroy_bleu_clair_a_revers` | `jean_destroy_bleu_clair_a_revers.webp` | `images/f7ffc2ea-400f-4965-b989-0b755b9db198.jpg` | Pants | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `claquettes_ajourees_anthracite` | `claquettes_ajourees_anthracite.webp` | `images/a3e5af58-cc70-48b8-85f7-cd160ba95968.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `derbies_noires_a_ornements_textiles` | `derbies_noires_a_ornements_textiles.webp` | `images/5846855b-5c89-430c-ba57-d1bed5cec856.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `baskets_epaisses_rose_poudre` | `baskets_epaisses_rose_poudre.webp` | `images/22d0ec9a-ff45-4c64-8f2f-76ca9f1ad164.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `sandales_fermees_a_brides_noires` | `sandales_fermees_a_brides_noires.webp` | `images/d9218439-14f1-46fa-8c35-f17f112b08fe.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bottines_marine_a_revers_ecru` | `bottines_marine_a_revers_ecru.webp` | `images/c224d361-b064-41e3-9c21-45335e840a6f.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `slip_on_lilas_en_toile` | `slip_on_lilas_en_toile.webp` | `images/523ba963-d904-425e-987c-4972f2800a5c.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `slip_on_creme_perforees` | `slip_on_creme_perforees.webp` | `images/e3b615cd-c024-41b3-b9fa-5040a23b2572.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `derbies_noires_perforees` | `derbies_noires_perforees.webp` | `images/24535295-abe3-4613-91f6-a7fe87954662.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `slip_on_a_carreaux_ecossais` | `slip_on_a_carreaux_ecossais.webp` | `images/7b400ce0-c065-4051-9b40-ce5c39dddc9d.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `derbies_tressees_beige_clair` | `derbies_tressees_beige_clair.webp` | `images/0e6871ee-7246-48ad-a356-a7fdde9878d2.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `mocassins_ajoures_kaki` | `mocassins_ajoures_kaki.webp` | `images/240f72f6-d5c3-4e64-9d59-179db8a37569.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `baskets_montantes_brun_rose` | `baskets_montantes_brun_rose.webp` | `images/f56febf3-452e-4eb2-a514-4b18f950c807.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `running_noire_en_maille_chinee` | `running_noire_en_maille_chinee.webp` | `images/ade4c3c3-86ce-4187-b601-989279c0592d.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `derbies_brun_chocolat` | `derbies_brun_chocolat.webp` | `images/35707ebd-0264-4bbf-b5f2-a33c5c4bff4d.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `bottines_fourrees_taupe` | `bottines_fourrees_taupe.webp` | `images/f72b6737-47de-4b8f-a1f0-a874d3d591b6.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `slip_on_a_fleurs_creme` | `slip_on_a_fleurs_creme.webp` | `images/6b4278ed-f15b-4989-ac9e-0dbf4361d6e0.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `mocassins_gris_a_perforations` | `mocassins_gris_a_perforations.webp` | `images/8a4f3de1-5971-48f6-ad93-64a6a1dec148.jpg` | Shoes | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_framboise_a_boutons_epaule` | `t_shirt_framboise_a_boutons_epaule.webp` | `images/ea7b6656-3f84-4eb3-9099-23e623fc1018.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_violet_delave` | `t_shirt_violet_delave.webp` | `images/8ec6a809-a037-4f2e-b7a8-2361ad62a3af.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_vert_eau_a_col_rond` | `t_shirt_vert_eau_a_col_rond.webp` | `images/ea3e5f1b-6987-4b1e-88f9-03659eba4dc7.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_court_rouge_cerise` | `t_shirt_court_rouge_cerise.webp` | `images/e396a61a-8045-4565-a6f1-a89cd5aab7f3.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_blanc_a_col_boutonne` | `t_shirt_blanc_a_col_boutonne.webp` | `images/68fc2f45-6c5d-4a57-a3e7-2f6a72a4c486.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_bleu_glacier_a_lisere_noir` | `t_shirt_bleu_glacier_a_lisere_noir.webp` | `images/dc458dbc-5d9d-47d1-bb39-f0d3f3327574.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_anthracite_effet_delave` | `t_shirt_anthracite_effet_delave.webp` | `images/8713b1fa-9037-4657-8eda-084d4e147dce.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_bleu_a_fines_rayures` | `t_shirt_bleu_a_fines_rayures.webp` | `images/b9b69d8d-2885-4ac1-8408-a5a379e7116e.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_rose_a_encolure_boutonnee` | `t_shirt_rose_a_encolure_boutonnee.webp` | `images/51ec2329-7f56-4cec-ae5e-a40b7f79268a.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_raye_marine_et_corail` | `t_shirt_raye_marine_et_corail.webp` | `images/7ac0ac0e-6c82-4e13-890e-5186a62b7807.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_sombre_a_motifs_avocats` | `t_shirt_sombre_a_motifs_avocats.webp` | `images/7325c0ac-3515-4181-b13c-7eb35e37c8e3.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_large_gris_pale` | `t_shirt_large_gris_pale.webp` | `images/0a85a584-cb49-4795-b2f1-7eebbf09399a.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_chine_brun_grise` | `t_shirt_chine_brun_grise.webp` | `images/76cea708-f235-4a37-aff3-4811830da0b7.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_bleu_brume_uni` | `t_shirt_bleu_brume_uni.webp` | `images/221712f1-c75e-4d28-b095-2c8495278151.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |
| `t_shirt_orange_vif` | `t_shirt_orange_vif.webp` | `images/955d8981-bfcc-4bca-8289-2d3bd3987b11.jpg` | T-Shirt | Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |

## Pièces restées en illustration (SVG, `assets/garments/`)

Pas de photo assez fidèle et sans logo dans le dataset : ces pièces gardent leur illustration vectorielle maison.

`hightop_white_grey`, `platform_white`, `bag_crossbody`, `chain_silver`, `scarf_football`.
