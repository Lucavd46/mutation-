"""Run locally without the source dataset or ONNX model."""
import csv
import hashlib
import json
from pathlib import Path
import unittest

from import_cc0 import CATALOG, CREDITS, GARMENTS, verify_image


class CatalogTests(unittest.TestCase):
    def test_seed_assets(self):
        data = json.loads(CATALOG.read_bytes())
        pieces = data["pieces"]
        self.assertEqual(len(pieces), 200)
        by_slug = {p["slug"]: p for p in pieces}
        self.assertEqual(len(by_slug), len(pieces))
        files = {p["file"] for p in pieces}
        self.assertEqual(len(files), len(pieces))
        for filename in files:
            self.assertTrue((GARMENTS / filename).is_file(), filename)
        for outfit in data["outfits"]:
            for slug in outfit["items"]:
                self.assertIn(slug, by_slug)

    def test_reviewed_batch(self):
        rows = []
        for name, count in (("sprint3.psv", 28), ("sprint3_200.psv", 121)):
            with Path(__file__).with_name(name).open(encoding="utf-8") as file:
                batch = list(csv.DictReader(file, delimiter="|"))
            self.assertEqual(len(batch), count)
            rows.extend(batch)
        self.assertEqual(len({r["image"] for r in rows}), len(rows))
        self.assertEqual(len({r["slug"] for r in rows}), len(rows))
        pieces = json.loads(CATALOG.read_bytes())["pieces"]
        by_slug = {p["slug"]: p for p in pieces}
        credits = CREDITS.read_text(encoding="utf-8")
        hashes = [hashlib.sha256((GARMENTS / p["file"]).read_bytes()).digest() for p in pieces]
        for row in rows:
            with self.subTest(slug=row["slug"]):
                p = by_slug[row["slug"]]
                self.assertEqual(p["file"], row["slug"] + ".webp")
                for key in ("name", "cat", "hex", "fit", "season"):
                    self.assertEqual(p[key], row[key])
                for key in ("colors", "universes"):
                    self.assertEqual(p[key], row[key].split(","))
                path = GARMENTS / p["file"]
                verify_image(path)
                self.assertEqual(hashes.count(hashlib.sha256(path.read_bytes()).digest()), 1)
                self.assertEqual(credits.count(row["image"]), 1)
                line = next(s for s in credits.splitlines() if row["image"] in s)
                self.assertIn(p["file"], line)
                self.assertIn("CC0 1.0", line)


if __name__ == "__main__":
    unittest.main()
