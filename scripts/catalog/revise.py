"""Rebuild the catalogue images listed in revisions.json (source photo, IS-Net matte, reviewed touch-ups).

Every polygon or box uses thousandths of the image being edited: the source photo, or the previous
catalogue file when the entry says "base": "v1" (read from git at the pinned commit).
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess

import cv2
import numpy as np
from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
V1_COMMIT = "6f5761c"
FRAME, CONTENT = 800, 688


def predict(session, rgb):
    """Raw IS-Net matte (0..1), same preprocessing as render.py."""
    sample = rgb.resize((1024, 1024), Image.Resampling.LANCZOS)
    tensor = (np.asarray(sample, dtype=np.float32) / 255.0 - 0.5).transpose(2, 0, 1)
    out = session.run([session.get_outputs()[0].name], {session.get_inputs()[0].name: tensor[None]})[0][0, 0]
    return (out - out.min()) / float(np.ptp(out))


def shape(size, points):
    """Filled mask of a box [x0,y0,x1,y1] or a polygon [[x,y],...]."""
    width, height = size
    mask = np.zeros((height, width), np.uint8)
    if not isinstance(points[0], list):
        x0, y0, x1, y1 = points
        points = [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]
    pts = np.round(np.array(points, np.float64) * [width / 1000, height / 1000]).astype(np.int32)
    cv2.fillPoly(mask, [pts], 1)
    return mask.astype(bool)


def grabcut(rgb, matte, entry):
    """Recover parts that IS-Net faded, from the colours it was sure about."""
    img = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    mask = np.where(matte > .5, cv2.GC_PR_FGD, cv2.GC_PR_BGD).astype(np.uint8)
    mask[cv2.erode((matte > .9).astype(np.uint8), np.ones((5, 5))) > 0] = cv2.GC_FGD
    far = cv2.dilate((matte > .05).astype(np.uint8), np.ones((9, 9)))
    mask[far == 0] = cv2.GC_BGD
    size = matte.shape[::-1]
    for points in entry.get("maybe", []):
        area = shape(size, points)
        mask[area & (mask == cv2.GC_BGD)] = cv2.GC_PR_FGD
    for points in entry.get("keep", []):
        mask[shape(size, points)] = cv2.GC_FGD
    for points in entry.get("cut", []):
        mask[shape(size, points)] = cv2.GC_BGD
    cv2.setRNGSeed(1)
    cv2.grabCut(img, mask, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    solid = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)).astype(np.uint8)
    solid = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, np.ones((5, 5)))
    solid = cv2.morphologyEx(solid, cv2.MORPH_OPEN, np.ones((5, 5)))
    return cv2.GaussianBlur(solid.astype(np.float32), (0, 0), 1.2)


def bow(alpha, side, depth):
    """Round off a straight edge left by the photo frame: nothing removed at its middle, `depth` at its ends."""
    turn = {"left": 0, "top": 1, "right": 2, "bottom": 3}[side]
    view = np.ascontiguousarray(np.rot90(alpha, turn))
    solid = view > .5
    first = int(np.nonzero(solid.any(0))[0][0])
    touching = solid[:, first:first + 3].any(1).astype(int)
    steps = np.flatnonzero(np.diff(np.concatenate([[0], touching, [0]])))
    start, stop = max(zip(steps[::2], steps[1::2]), key=lambda r: r[1] - r[0])
    middle, half = (start + stop - 1) / 2, max((stop - start) / 2, 1)
    columns = np.arange(view.shape[1])
    for row in range(max(0, int(middle - half * 1.8)), min(view.shape[0], int(middle + half * 1.8) + 1)):
        t = abs((row - middle) / half)
        bend = t ** 2.2 if t <= 1 else (1 + np.cos(np.pi * (t - 1) / .8)) / 2
        limit = first + depth * view.shape[1] / 1000 * bend
        view[row] *= np.clip(columns - limit + .5, 0, 1)
    return np.ascontiguousarray(np.rot90(view, -turn))


def grain(rgb, area, base):
    """Fill `area` with `base` plus the fine grain measured around it."""
    ring = cv2.dilate(area.astype(np.uint8), np.ones((9, 9))).astype(bool) & ~area
    fine = rgb.astype(np.float32) - cv2.GaussianBlur(rgb, (0, 0), 1.5)
    noise = cv2.GaussianBlur(np.random.default_rng(1).normal(0, 1, area.shape).astype(np.float32), (0, 0), .7)
    noise *= min(float(np.median(np.abs(fine[ring]))) * 1.2, 4) / max(float(noise.std()), 1e-6)
    filled = np.clip(base.astype(np.float32) + noise[..., None], 0, 255)
    soft = cv2.GaussianBlur(area.astype(np.float32), (0, 0), .7)[..., None]
    soft[area] = np.maximum(soft[area], .9)
    return np.round(rgb * (1 - soft) + filled * soft).astype(np.uint8)


def components(alpha, minimum):
    """Drop specks smaller than a share of the largest part."""
    count, labels, stats, _ = cv2.connectedComponentsWithStats((alpha > .15).astype(np.uint8), connectivity=8)
    if count < 3:
        return alpha
    areas = stats[1:, cv2.CC_STAT_AREA]
    keep = [i + 1 for i, a in enumerate(areas) if a >= minimum * areas.max()]
    near = cv2.dilate(np.isin(labels, keep).astype(np.uint8), np.ones((3, 3)))
    return alpha * near


def defringe(rgb, alpha, inset, reach):
    """Move the edge inwards and repaint it with the colour found further inside the garment."""
    solid = (alpha > .5).astype(np.uint8)
    if inset:
        dist = cv2.distanceTransform(solid, cv2.DIST_L2, 5)
        alpha = np.minimum(alpha, np.clip((dist - inset + .8) / 1.6, 0, 1))
    core = cv2.distanceTransform(solid, cv2.DIST_L2, 5) > inset + reach
    if not core.any():
        return rgb, alpha
    _, labels = cv2.distanceTransformWithLabels((~core).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    ys, xs = np.nonzero(core)
    lookup = np.zeros((labels.max() + 1, 2), np.int64)
    lookup[labels[ys, xs]] = np.stack([ys, xs], 1)
    source = lookup[labels]
    painted = rgb[source[..., 0], source[..., 1]]
    painted = cv2.GaussianBlur(painted, (0, 0), .8)
    out = rgb.copy()
    out[~core] = painted[~core]
    return out, alpha


def retouch(rgb, alpha, entry):
    """Remove labels and marks: `erase` diffuses the surroundings, `paint` uses a sampled colour, `clone` copies."""
    size = alpha.shape[::-1]
    for points in entry.get("erase", []):
        area = shape(size, points)
        # Le décor autour du vêtement ne doit pas couler dans la zone effacée.
        outside = (alpha < .6) & ~area
        filled = cv2.inpaint(rgb, (area | outside).astype(np.uint8), 4, cv2.INPAINT_TELEA)
        rgb = grain(rgb, area, filled)
    for points, (sx, sy) in entry.get("paint", []):
        area = shape(size, points)
        x, y, r = round(sx * size[0] / 1000), round(sy * size[1] / 1000), max(2, round(size[0] * .006))
        colour = np.median(rgb[y - r:y + r + 1, x - r:x + r + 1].reshape(-1, 3), axis=0)
        rgb = grain(rgb, area, np.broadcast_to(colour, rgb.shape))
    for x0, y0, x1, y1, dx, dy in entry.get("clone", []):
        area = shape(size, [x0, y0, x1, y1])
        soft = cv2.GaussianBlur(area.astype(np.float32), (0, 0), 1.5)[..., None]
        moved = np.roll(rgb, (-round(dy * size[1] / 1000), -round(dx * size[0] / 1000)), (0, 1))
        rgb = np.clip(rgb * (1 - soft) + moved * soft, 0, 255).astype(np.uint8)
    return rgb


def build(entry, slug, dataset, session, mattes=None):
    if entry.get("base") == "v1":
        blob = subprocess.run(
            ["git", "-C", str(ROOT), "show", f"{V1_COMMIT}:apps/api/static/garments/{slug}.webp"],
            check=True, capture_output=True).stdout
        img = np.asarray(Image.open(io.BytesIO(blob)).convert("RGBA"))
        rgb, matte = img[..., :3].copy(), img[..., 3].astype(np.float32) / 255
        alpha = matte
    else:
        with Image.open(dataset / "images" / f"{entry['image']}.jpg") as raw:
            photo = ImageOps.exif_transpose(raw).convert("RGB")
        cached = mattes / f"{entry['image']}.npy" if mattes else None
        matte = np.load(cached).astype(np.float32) if cached and cached.exists() else predict(session, photo)
        matte = cv2.resize(matte.astype(np.float32), photo.size, interpolation=cv2.INTER_LINEAR)
        rgb = np.asarray(photo).copy()
        low = entry.get("low", .32)
        alpha = np.clip((matte - low) / .55, 0, 1)
    size = matte.shape[::-1]
    if entry.get("grabcut"):
        alpha = grabcut(rgb, matte, entry)
    for points in entry.get("keep", []):
        alpha = np.maximum(alpha, shape(size, points).astype(np.float32))
    for points in entry.get("cut", []):
        alpha = np.where(shape(size, points), 0, alpha)
    alpha = components(alpha.astype(np.float32), entry.get("speck", .02))
    if entry.get("fill"):
        # Trous intérieurs (semelle, étiquette, pli clair) effacés à tort par le modèle.
        contours, tree = cv2.findContours((alpha > .95).astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
        for contour, node in zip(contours, tree[0]):
            if node[3] >= 0:
                hole = np.zeros(alpha.shape, np.uint8)
                cv2.drawContours(hole, [contour], -1, 1, cv2.FILLED)
                alpha = np.maximum(alpha, hole.astype(np.float32))
    if entry.get("unred"):
        rgb[..., 0] = np.minimum(rgb[..., 0], rgb[..., 1:].max(2))
    if "saturation" in entry:
        # Reflet coloré du décor sur une matière neutre.
        grey = rgb.astype(np.float32) @ np.array([.299, .587, .114], np.float32)
        rgb = np.round(grey[..., None] * (1 - entry["saturation"]) + rgb * entry["saturation"]).astype(np.uint8)
    rgb = retouch(rgb, alpha, entry)
    for side, depth in entry.get("bow", {}).items():
        alpha = bow(alpha, side, depth)
    # Contour calculé à 2x puis lissé : pas d'escalier quand la photo source est petite.
    double = (size[0] * 2, size[1] * 2)
    rgb = cv2.resize(rgb, double, interpolation=cv2.INTER_CUBIC)
    alpha = np.clip(cv2.resize(alpha, double, interpolation=cv2.INTER_CUBIC), 0, 1)
    alpha = np.clip((cv2.GaussianBlur(alpha, (0, 0), 2) - .5) * 2.2 + .5, 0, 1)
    rgb, alpha = defringe(rgb, alpha, 2 * entry.get("inset", 1.5), 3)
    alpha[alpha < .03] = 0
    item = Image.fromarray(np.dstack([rgb, np.round(alpha * 255).astype(np.uint8)]))
    item = item.crop(item.getchannel("A").getbbox())
    # Couleurs prémultipliées : le redimensionnement ne ramène pas de couleur du décor sur le contour.
    pre = np.asarray(item).astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255
    scale = CONTENT / max(item.size)
    dims = (max(1, round(item.width * scale)), max(1, round(item.height * scale)))
    planes = [np.asarray(Image.fromarray(pre[..., c]).resize(dims, Image.Resampling.LANCZOS)) for c in range(4)]
    a = np.clip(planes[3], 0, 255)
    colour = np.dstack([np.clip(p * 255 / np.maximum(a, 1), 0, 255) for p in planes[:3]])
    item = Image.fromarray(np.round(np.dstack([colour, a])).astype(np.uint8))
    frame = Image.new("RGBA", (FRAME, FRAME))
    frame.paste(item, ((FRAME - item.width) // 2, (FRAME - item.height) // 2))
    if "post" in entry:
        # Derniers détails, repérés sur l'image finale.
        done = np.asarray(frame)
        alpha = done[..., 3].astype(np.float32) / 255
        for points in entry["post"].get("cut", []):
            alpha = alpha * (1 - cv2.GaussianBlur(shape((FRAME, FRAME), points).astype(np.float32), (0, 0), .8))
        rgb = retouch(done[..., :3].copy(), alpha, entry["post"])
        frame = Image.fromarray(np.dstack([rgb, np.round(alpha * 255).astype(np.uint8)]))
    return frame


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dataset", type=Path)
    parser.add_argument("model", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("slugs", nargs="*")
    parser.add_argument("--mattes", type=Path, help="Folder of cached <uuid>.npy mattes")
    args = parser.parse_args()
    import onnxruntime as ort
    from render import ISNET_SHA256
    with args.model.open("rb") as model:
        if hashlib.file_digest(model, "sha256").hexdigest() != ISNET_SHA256:
            parser.error("Expected the pinned isnet-general-use.onnx file")
    entries = json.loads((HERE / "revisions.json").read_text(encoding="utf-8"))
    args.out.mkdir(parents=True, exist_ok=True)
    session = ort.InferenceSession(str(args.model), providers=["CPUExecutionProvider"])
    for slug in args.slugs or entries:
        target = args.out / entries[slug]["file"]
        build(entries[slug], slug, args.dataset, session, args.mattes).save(target, quality=82, method=5)
        print(slug, target.name, flush=True)


if __name__ == "__main__":
    main()
