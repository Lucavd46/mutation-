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

## Pièces restées en illustration (SVG, `assets/garments/`)

Pas de photo assez fidèle et sans logo dans le dataset : ces pièces gardent leur illustration vectorielle maison.

`hightop_white_grey`, `platform_white`, `bag_crossbody`, `chain_silver`, `scarf_football`.
