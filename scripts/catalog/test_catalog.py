"""Run locally without the source dataset or ONNX model (Pillow and NumPy only)."""
import csv
import hashlib
import json
from pathlib import Path
import re
import tempfile
import unittest

import numpy as np
from PIL import Image, ImageOps

from checks import (COLORS, SEMI_TRANSPARENT, SILHOUETTE, STRAIGHT_EDGE, alpha_of, overlap, semi_transparency,
                    silhouette, straight_edges, suspicions)
from import_cc0 import CATALOG, CREDITS, GARMENTS, verify_image

HERE = Path(__file__).resolve().parent
# Bord droit ou transparence vérifiés à l'œil en taille réelle : la clé est le fichier, donc toute
# nouvelle version de l'image doit être regardée de nouveau.
REVIEWED = {
    **dict.fromkeys(("hightop_white_grey.png", "platform_white.png", "bag_crossbody.png", "chain_silver.png",
                     "scarf_football.png"), "illustration maison avec ombre portée"),
    "glasses_oval_tint.webp": "verres teintés translucides",
    "glasses_shield.webp": "barre supérieure droite",
    **dict.fromkeys(("beanie_navy.webp", "hoodie_mint.webp", "bonnet_court_anthracite_a_revers.webp",
                     "doudoune_longue_vieux_rose_v2.webp", "jean_evase_a_rayures_verticales_v2.webp",
                     "t_shirt_framboise_a_boutons_epaule_v2.webp", "t_shirt_violet_delave_v2.webp",
                     "t_shirt_vert_eau_a_col_rond_v2.webp", "t_shirt_court_rouge_cerise.webp",
                     "t_shirt_bleu_glacier_a_lisere_noir_v2.webp"), "ourlet ou revers droit"),
    **dict.fromkeys(("pantalon_vert_menthe_a_lacage.webp",), "ceinture droite"),
    **dict.fromkeys(("cargo_beige_v2.webp", "jean_bleu_ciel_a_ourlets_bruts_v2.webp", "jogging_noir_sans_motif.webp",
                     "jean_brut_bleu_petrole_v2.webp", "jean_bleu_clair_classique.webp",
                     "jogging_sable_a_cordon_blanc.webp", "jogging_bouffant_bleu_nuit.webp",
                     "pantalon_noir_a_double_boutonnage.webp"), "jambe droite posée à la verticale"),
    **dict.fromkeys(("hoodie_grey.webp", "hoodie_plum.webp", "hoodie_blue_marl.webp", "pull_fin_bordeaux_v2.webp",
                     "cardigan_boutonne_gris_chine.webp"), "manche posée le long du corps"),
    "skate_black.webp": "flanc de semelle droit",
}
# Deux pièces assumées sur la même photo (rayures ajoutées, voir CREDITS.md).
SAME_PHOTO = {frozenset(("tee_white_heavy", "jersey_stripe_blue"))}


def manifests():
    rows = []
    for name, count in (("sprint3.psv", 28), ("sprint3_200.psv", 121)):
        with (HERE / name).open(encoding="utf-8") as file:
            batch = list(csv.DictReader(file, delimiter="|"))
        assert len(batch) == count, name
        rows.extend(batch)
    return rows


class CatalogTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads(CATALOG.read_bytes())
        cls.pieces = cls.data["pieces"]
        cls.by_slug = {p["slug"]: p for p in cls.pieces}
        cls.revisions = json.loads((HERE / "revisions.json").read_text(encoding="utf-8"))
        cls.credits = CREDITS.read_text(encoding="utf-8")
        cls.alphas = {p["slug"]: alpha_of(GARMENTS / p["file"]) for p in cls.pieces}

    def test_seed_assets(self):
        self.assertEqual(len(self.pieces), 200)
        self.assertEqual(len(self.by_slug), 200)
        self.assertEqual(len({p["name"].lower() for p in self.pieces}), 200)
        files = {p["file"] for p in self.pieces}
        self.assertEqual(len(files), 200)
        on_disk = {f.name for f in GARMENTS.iterdir() if f.suffix in (".webp", ".png")}
        self.assertEqual(on_disk, files, "fichier manquant ou orphelin")
        for outfit in self.data["outfits"]:
            for slug in outfit["items"]:
                self.assertIn(slug, self.by_slug)

    def test_transparent_margin(self):
        """L'application coupe 3 % du bord des contours teintés (B-064) : aucun vêtement ne doit y arriver."""
        for p in self.pieces:
            with Image.open(GARMENTS / p["file"]) as image:
                left, top, right, bottom = image.convert("RGBA").getchannel("A").getbbox()
                margin = min(left / image.width, top / image.height, 1 - right / image.width, 1 - bottom / image.height)
            self.assertGreaterEqual(margin, 0.04, p["file"])

    def test_file_names_are_versioned(self):
        """Le seed retrouve une pièce existante grâce à <slug>.webp puis <slug>_vN.webp."""
        for p in self.pieces:
            self.assertRegex(p["file"], rf"^{re.escape(p['slug'])}(_v[2-9])?\.(webp|png)$")
        for slug, entry in self.revisions.items():
            self.assertEqual(self.by_slug[slug]["file"], entry["file"])

    def test_vocabulary(self):
        categories = {c["id"] for c in self.data["categories"]}
        universes = {u["id"] for u in self.data["universes"]}
        for p in self.pieces:
            with self.subTest(slug=p["slug"]):
                self.assertTrue(1 <= len(p["colors"]) <= 3)
                self.assertEqual(len(set(p["colors"])), len(p["colors"]))
                self.assertLessEqual(set(p["colors"]), set(COLORS))
                self.assertIn(p["cat"], categories)
                self.assertTrue(2 <= len(p["universes"]) <= 3, p["universes"])
                self.assertLessEqual(set(p["universes"]), universes)
                self.assertRegex(p["hex"], r"^#[0-9A-F]{6}$")

    def test_cutouts_reviewed(self):
        """Bord droit (≥ 100 px) ou semi-transparence (> 12 %) : à regarder avant d'accepter."""
        for p in self.pieces:
            with self.subTest(file=p["file"]):
                doubts = suspicions(GARMENTS / p["file"])
                if p["file"] in REVIEWED:
                    self.assertTrue(doubts, "exception devenue inutile")
                else:
                    self.assertEqual(doubts, [])

    def test_no_shared_photo(self):
        shapes = {slug: silhouette(alpha) for slug, alpha in self.alphas.items()}
        slugs = list(shapes)
        for i, first in enumerate(slugs):
            for second in slugs[i + 1:]:
                score = overlap(shapes[first], shapes[second])
                if frozenset((first, second)) in SAME_PHOTO:
                    self.assertGreaterEqual(score, SILHOUETTE)
                else:
                    self.assertLess(score, SILHOUETTE, f"{first} / {second} : même photo ?")

    def test_checks_catch_defects(self):
        """Les contrôles réagissent à une pièce tronquée, délavée ou retournée en miroir."""
        alpha = self.alphas["bomber_orange"]
        self.assertLess(max(straight_edges(alpha).values()), STRAIGHT_EDGE)
        cut = alpha.copy()
        cut[:, 600:] = 0
        self.assertGreaterEqual(straight_edges(cut)["droite"], STRAIGHT_EDGE)
        self.assertGreater(semi_transparency((alpha * .6).astype(np.uint8)), SEMI_TRANSPARENT)
        with tempfile.TemporaryDirectory() as folder:
            mirrored = Path(folder) / "mirror.webp"
            with Image.open(GARMENTS / self.by_slug["cargo_olive"]["file"]) as img:
                ImageOps.mirror(img).save(mirrored)
            self.assertGreater(overlap(silhouette(self.alphas["cargo_olive"]), silhouette(alpha_of(mirrored))), .98)

    def test_reviewed_batch(self):
        rows = manifests()
        self.assertEqual(len({r["image"] for r in rows}), len(rows))
        self.assertEqual(len({r["slug"] for r in rows}), len(rows))
        hashes = [hashlib.sha256((GARMENTS / p["file"]).read_bytes()).digest() for p in self.pieces]
        for row in rows:
            with self.subTest(slug=row["slug"]):
                p = self.by_slug[row["slug"]]
                for key in ("name", "cat", "hex", "fit", "season"):
                    self.assertEqual(p[key], row[key])
                for key in ("colors", "universes"):
                    self.assertEqual(p[key], row[key].split(","))
                path = GARMENTS / p["file"]
                verify_image(path)
                self.assertEqual(hashes.count(hashlib.sha256(path.read_bytes()).digest()), 1)
                self.assertEqual(self.credits.count(row["image"]), 1)
                line = next(s for s in self.credits.splitlines() if row["image"] in s)
                self.assertIn(f"`{p['file']}`", line)
                self.assertIn("CC0 1.0", line)

    def test_credits_match_files(self):
        lines = {m[1]: line for line in self.credits.splitlines() if (m := re.match(r"\| `(\w+)` \|", line))}
        for p in self.pieces:
            if p["file"].endswith(".webp"):
                self.assertIn(f"| `{p['file']}` |", lines[p["slug"]])
        for slug, entry in self.revisions.items():
            verify_image(GARMENTS / entry["file"])
            if "image" in entry:
                self.assertIn(f"images/{entry['image']}.jpg", lines[slug])


if __name__ == "__main__":
    unittest.main()
