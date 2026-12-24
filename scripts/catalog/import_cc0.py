"""Check an approved CC0 batch. Append files, seed records and credits only with --apply."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import re
from uuid import UUID

from PIL import Image

from checks import COLORS, suspicions

API = Path(__file__).resolve().parents[2] / "apps/api"
GARMENTS = API / "static/garments"
CREDITS = GARMENTS / "CREDITS.md"
CATALOG = API / "seed-data/catalog.json"


def read_utf8(path):
    return path.read_bytes().decode("utf-8")


def verify_image(path):
    with Image.open(path) as img:
        if img.format != "WEBP" or img.size != (800, 800) or img.mode != "RGBA":
            raise ValueError(f"Expected transparent 800x800 WebP: {path}")
        alpha = img.getchannel("A")
        bbox = alpha.getbbox()
        if not bbox or alpha.getextrema() != (0, 255) or min(*bbox[:2], 800-bbox[2], 800-bbox[3]) < 50:
            raise ValueError(f"Empty, faded or clipped cutout: {path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dataset", type=Path)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("cutouts", type=Path)
    parser.add_argument("--apply", action="store_true", help="Write the reviewed batch")
    parser.add_argument("--reviewed", nargs="*", default=[], metavar="SLUG",
                        help="Straight edge or transparency accepted after looking at the image full size")
    args = parser.parse_args()
    with (args.dataset / "images.csv").open(encoding="utf-8") as file:
        labels = {r["image"]: r["label"] for r in csv.DictReader(file) if r["kids"] == "False"}
    with args.manifest.open(encoding="utf-8-sig") as file:
        rows = list(csv.DictReader(file, delimiter="|"))
    if not rows:
        parser.error("Empty batch")

    original = read_utf8(CATALOG)
    catalog = json.loads(original)
    credits = read_utf8(CREDITS)
    slugs = {p["slug"] for p in catalog["pieces"]}
    hashes = {hashlib.sha256(f.read_bytes()).digest() for f in GARMENTS.glob("*.webp")}
    pending = {}
    lines = []
    for row in rows:
        source, slug = row["image"], row["slug"]
        if str(UUID(source)) != source or source not in labels or source in credits:
            parser.error(f"Invalid or reused source {source}")
        if not re.fullmatch(r"[a-z][a-z0-9_]*", slug) or slug in slugs:
            parser.error(f"Invalid or reused slug {slug}")
        tags = row["universes"].split(",")
        if (row["cat"] not in {r["id"] for r in catalog["categories"]}
                or not set(tags) <= {r["id"] for r in catalog["universes"]}
                or len(set(tags)) != len(tags)
                or not set(row["colors"].split(",")) <= set(COLORS)
                or not re.fullmatch("#[0-9A-F]{6}", row["hex"])
                or not all(row.get(k, "").strip() for k in ("name", "fit", "season", "colors"))):
            parser.error(f"Invalid metadata for {slug}")
        path = args.cutouts / f"{source}.webp"
        target = GARMENTS / f"{slug}.webp"
        verify_image(path)
        doubts = suspicions(path)
        if doubts and slug not in args.reviewed:
            parser.error(f"Look at {path} ({', '.join(doubts)}), then pass --reviewed {slug}")
        payload = path.read_bytes()
        digest = hashlib.sha256(payload).digest()
        if target.exists() or digest in hashes or source in pending:
            parser.error(f"Duplicate image for {slug}")
        slugs.add(slug)
        hashes.add(digest)
        pending[source] = (target, payload)
        catalog["pieces"].append({
            "slug": slug, "name": row["name"], "cat": row["cat"],
            "colors": row["colors"].split(","), "hex": row["hex"],
            "universes": tags, "fit": row["fit"], "season": row["season"],
            "popularity": 0, "file": target.name,
        })
        lines.append(
            f"| `{slug}` | `{target.name}` | `images/{source}.jpg` | {labels[source]} | "
            "Clothing dataset (A. Grigorev et contributeurs) | CC0 1.0 | IS-Net |"
        )

    newline = "\r\n" if "\r\n" in credits else "\n"
    section = newline * 2 + "## Pièces restées"
    if credits.count(section) != 1:
        parser.error("Missing credit table")
    credits = credits.replace(section, newline + newline.join(lines) + section)
    updated = json.dumps(catalog, indent=1, ensure_ascii=False)
    if "\r\n" in original:
        updated = updated.replace("\n", "\r\n")
    if args.apply:
        for target, payload in pending.values():
            with target.open("xb") as file:
                file.write(payload)
        CREDITS.write_bytes(credits.encode("utf-8"))
        CATALOG.write_bytes(updated.encode("utf-8"))
    print(f"{'Imported' if args.apply else 'Validated'} {len(rows)} pieces, total {len(slugs)}")


if __name__ == "__main__":
    main()
