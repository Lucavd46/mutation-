"""Mesure la boîte utile (pixels visibles) de chaque image du catalogue et génère la table de l'app.

    python3 scripts/catalog/garment_boxes.py           # régénère la table
    python3 scripts/catalog/garment_boxes.py --check   # échoue si la table n'est plus à jour

À relancer après tout ajout ou remplacement d'image dans apps/api/static/garments.
"""
import argparse
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GARMENTS = ROOT / "apps/api/static/garments"
CATALOG = ROOT / "apps/api/seed-data/catalog.json"
OUT = ROOT / "apps/mobile/lib/widgets/garment_boxes.g.dart"
ALPHA = 30  # en dessous : ombre ou halo de détourage


def box(path):
    """(gauche, haut, largeur, hauteur) en millièmes du carré où l'app affiche l'image (BoxFit.contain)."""
    with Image.open(path) as img:
        mask = img.convert("RGBA").getchannel("A").point(lambda a: 255 if a > ALPHA else 0)
    bounds = mask.getbbox()
    if not bounds:
        raise ValueError(f"Image vide : {path}")
    side = max(mask.size)
    dx, dy = (side - mask.width) / 2, (side - mask.height) / 2
    left, top, right, bottom = bounds
    return [round(1000 * v / side) for v in (left + dx, top + dy, right - left, bottom - top)]


def render():
    pieces = json.loads(CATALOG.read_text(encoding="utf-8"))["pieces"]
    rows = {Path(p["file"]).stem: box(GARMENTS / p["file"]) for p in pieces}
    lines = [
        "// GÉNÉRÉ par scripts/catalog/garment_boxes.py, ne pas modifier à la main.",
        "/// Boîte utile de chaque image du catalogue : gauche, haut, largeur, hauteur en millièmes du carré affiché.",
        "const garmentBoxes = <String, (int, int, int, int)>{",
        *(f"  '{k}': ({', '.join(map(str, v))})," for k, v in sorted(rows.items())),
        "};",
    ]
    return "\n".join(lines) + "\n", len(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="Vérifie sans écrire")
    args = parser.parse_args()
    text, count = render()
    if args.check:
        if not OUT.is_file() or OUT.read_text(encoding="utf-8") != text:
            sys.exit(f"{OUT.name} n'est pas à jour : relancer garment_boxes.py")
        print(f"{OUT.name} à jour, {count} images")
    else:
        OUT.write_text(text, encoding="utf-8")
        print(f"{OUT.relative_to(ROOT)} : {count} images")


if __name__ == "__main__":
    main()
