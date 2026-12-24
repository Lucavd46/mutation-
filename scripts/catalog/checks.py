"""Image and vocabulary checks shared by import_cc0.py and test_catalog.py (Pillow + NumPy)."""
import numpy as np
from PIL import Image

# Libellés français des 17 valeurs ColorName du contrat (docs/api/openapi.yaml).
COLORS = ("noir", "blanc", "gris", "beige", "marron", "rouge", "orange", "jaune", "vert", "kaki",
          "bleu", "marine", "violet", "rose", "argent", "or", "multicolore")

STRAIGHT_EDGE = 100  # px : au-delà, la photo d'origine coupe souvent la pièce
SEMI_TRANSPARENT = .12  # part des pixels visibles : au-delà, le détourage a effacé de la matière
SILHOUETTE = .95  # recouvrement au-delà duquel deux silhouettes sont la même photo


def alpha_of(path):
    with Image.open(path) as img:
        return np.asarray(img.convert("RGBA"))[..., 3]


def straight_edges(alpha):
    """Longest run of rows (or columns) whose first solid pixel touches each side of the garment."""
    solid = alpha > 128
    ys, xs = np.nonzero(solid)
    solid = solid[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    views = {"gauche": solid, "droite": solid[:, ::-1], "haut": solid.T, "bas": solid.T[:, ::-1]}
    runs = {}
    for side, view in views.items():
        touching = (view.any(1) & (view.argmax(1) <= 1)).astype(int)
        steps = np.flatnonzero(np.diff(np.concatenate([[0], touching, [0]])))
        runs[side] = int((steps[1::2] - steps[::2]).max(initial=0))
    return runs


def semi_transparency(alpha):
    visible = alpha > 16
    return float(((alpha > 20) & (alpha < 235)).sum() / max(int(visible.sum()), 1))


def silhouette(alpha, side=96):
    ys, xs = np.nonzero(alpha > 128)
    crop = Image.fromarray(alpha[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    ratio = crop.width / crop.height
    return ratio, np.asarray(crop.resize((side, side), Image.Resampling.BILINEAR)) > 128


def overlap(first, second):
    """Best overlap of two silhouettes, also comparing the mirrored one."""
    (ratio_a, a), (ratio_b, b) = first, second
    if abs(ratio_a / ratio_b - 1) > .06:
        return 0.0
    return max(float((a & m).sum() / (a | m).sum()) for m in (b, b[:, ::-1]))


def suspicions(path):
    """Reasons to look at a cutout again. A straight hem is legitimate: a person decides."""
    alpha = alpha_of(path)
    found = [f"bord droit {side} {run} px" for side, run in straight_edges(alpha).items() if run >= STRAIGHT_EDGE]
    if semi_transparency(alpha) > SEMI_TRANSPARENT:
        found.append(f"semi-transparence {semi_transparency(alpha):.0%}")
    return found
