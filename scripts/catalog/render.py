"""Render explicitly selected CC0 garments for review, outside the application."""
import argparse
import csv
import hashlib
from pathlib import Path
from uuid import UUID

import numpy as np
import onnxruntime as ort
from PIL import Image, ImageOps

ISNET_SHA256 = "60920e99c45464f2ba57bee2ad08c919a52bbf852739e96947fbb4358c0d964a"


def render(session, source, target):
    with Image.open(source) as raw:
        rgb = ImageOps.exif_transpose(raw).convert("RGB")
    sample = rgb.resize((1024, 1024), Image.Resampling.LANCZOS)
    tensor = (np.asarray(sample, dtype=np.float32) / 255.0 - 0.5).transpose(2, 0, 1)
    output = session.run([session.get_outputs()[0].name],
                         {session.get_inputs()[0].name: tensor[None]})
    matte = output[0][0, 0]
    span = float(np.ptp(matte))
    if span < 1e-5:
        raise ValueError(f"No foreground in {source}")
    opacity = np.clip(((matte - matte.min()) / span - .32) / .55, 0, 1)
    alpha = Image.fromarray((opacity * 255).astype(np.uint8))
    alpha = alpha.resize(rgb.size, Image.Resampling.BILINEAR)
    rgb.putalpha(alpha)
    item = rgb.crop(alpha.getbbox())
    item = ImageOps.contain(item, (688, 688), method=Image.Resampling.LANCZOS)
    frame = Image.new("RGBA", (800, 800))
    frame.paste(item, ((800 - item.width) // 2, (800 - item.height) // 2))
    frame.save(target, quality=82, method=5)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dataset", type=Path)
    parser.add_argument("model", type=Path)
    parser.add_argument("selection", type=Path, help="One source UUID per line or a reviewed PSV manifest")
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    with args.model.open("rb") as model:
        if hashlib.file_digest(model, "sha256").hexdigest() != ISNET_SHA256:
            parser.error("Expected the pinned isnet-general-use.onnx file")
    with (args.dataset / "images.csv").open(encoding="utf-8") as rows:
        eligible = {r["image"] for r in csv.DictReader(rows) if r["kids"] == "False"}
    sources = args.selection.read_text(encoding="utf-8-sig").splitlines()
    if sources and sources[0].startswith("image|"):
        sources = [r["image"] for r in csv.DictReader(sources, delimiter="|")]
    if not sources or len(set(sources)) != len(sources):
        parser.error("Empty or duplicate selection")
    for src in sources:
        if str(UUID(src)) != src or src not in eligible:
            parser.error(f"Invalid source {src}")
    args.out.mkdir(parents=True, exist_ok=True)
    opts = ort.SessionOptions()
    opts.intra_op_num_threads = 3
    engine = ort.InferenceSession(str(args.model), opts, providers=["CPUExecutionProvider"])
    for i, src in enumerate(sources, 1):
        output = args.out / (src + ".webp")
        if not output.exists():
            render(engine, args.dataset / "images" / (src + ".jpg"), output)
        print(f"{i}/{len(sources)} {src}", flush=True)


if __name__ == "__main__":
    main()
