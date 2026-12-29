#!/usr/bin/env python3
"""Minimal gerbv drop-in shim for gerber2ems using gerbonara + resvg-py.

gerbv in nixpkgs depends on gtk2, which is marked broken on both Linux and
macOS. gerber2ems invokes gerbv in one place (`importer.gbr_to_png`) to render
an Edge_Cuts layer (blue channel) and a copper layer (green channel) onto a
shared black background at a given DPI.

Because gerber2ems discards gerbv's stdout, stderr, and return code, this shim
validates its inputs and output and writes atomically so failures surface
immediately instead of producing a silent corrupt PNG.
"""

from __future__ import annotations

import io
import os
import re
import sys
import tempfile
from pathlib import Path

import numpy as np
import PIL.Image
import resvg_py
from gerbonara import GerberFile
from gerbonara.utils import MM

PIL.Image.MAX_IMAGE_PIXELS = None


def parse_args(argv: list[str]) -> tuple[list[str], Path, float]:
    files: list[str] = []
    out_path: str | None = None
    dpi: float | None = None
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg in ("-o", "--output"):
            out_path = argv[i + 1]
            i += 2
        elif arg.startswith("--output="):
            out_path = arg.split("=", 1)[1]
            i += 1
        elif arg == "--dpi":
            dpi = float(argv[i + 1])
            i += 2
        elif arg.startswith("--dpi="):
            dpi = float(arg.split("=", 1)[1])
            i += 1
        elif arg in ("--background", "--foreground", "--border", "--export"):
            i += 2
        elif arg.startswith(("--background=", "--foreground=", "--border=", "--export=")):
            i += 1
        elif arg in ("-a", "--antialias"):
            i += 1
        elif arg.startswith("-"):
            raise ValueError(f"unsupported gerbv option: {arg}")
        else:
            files.append(arg)
            i += 1

    if len(files) != 2 or out_path is None or dpi is None or dpi <= 0:
        raise ValueError(
            f"expected 2 gerber files, -o <png>, and --dpi <float>; got files={files!r}, out={out_path!r}, dpi={dpi!r}"
        )
    return files, Path(out_path), dpi


def render_layer(layer: GerberFile, bounds: tuple[tuple[float, float], tuple[float, float]], width: int, height: int) -> np.ndarray:
    if not layer.objects:
        return np.zeros((height, width), dtype=np.uint8)

    svg = str(
        layer.to_svg(
            force_bounds=bounds,
            arg_unit=MM,
            svg_unit=MM,
            fg="white",
            bg="black",
        )
    )
    svg = re.sub(r'(<svg[^>]*?)\swidth="[^"]*"', rf'\1 width="{width}px"', svg, count=1)
    svg = re.sub(r'(<svg[^>]*?)\sheight="[^"]*"', rf'\1 height="{height}px"', svg, count=1)

    png_bytes = bytes(resvg_py.svg_to_bytes(svg_string=svg, background="black"))
    img = PIL.Image.open(io.BytesIO(png_bytes)).convert("L")
    if abs(img.width - width) > 1 or abs(img.height - height) > 1:
        raise RuntimeError(f"rendered size {img.size} disagrees with target {(width, height)}")
    if img.size != (width, height):
        img = img.resize((width, height))
    return np.asarray(img, dtype=np.uint8)


def main() -> int:
    try:
        files, out_path, dpi = parse_args(sys.argv[1:])
        layers = [GerberFile.open(f) for f in files]
        bboxes = [g.bounding_box(MM) for g in layers if g.objects]
        if not bboxes:
            raise RuntimeError("all input gerber layers are empty")

        x0 = min(b[0][0] for b in bboxes)
        y0 = min(b[0][1] for b in bboxes)
        x1 = max(b[1][0] for b in bboxes)
        y1 = max(b[1][1] for b in bboxes)
        width = max(1, round((x1 - x0) / 25.4 * dpi))
        height = max(1, round((y1 - y0) / 25.4 * dpi))
        bounds = ((x0, y0), (x1, y1))

        edge_ch = render_layer(layers[0], bounds, width, height)
        copper_ch = render_layer(layers[1], bounds, width, height)
        if int(edge_ch.max()) <= 0x3F:
            raise RuntimeError(f"edge-cuts layer {files[0]!r} produced an empty blue channel")

        rgb = np.dstack([np.zeros_like(edge_ch), copper_ch, edge_ch])
        out_path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(dir=out_path.parent, suffix=".png")
        os.close(fd)
        try:
            PIL.Image.fromarray(rgb, mode="RGB").save(tmp_name, format="PNG", compress_level=1)
            os.replace(tmp_name, out_path)
        except Exception:
            if os.path.exists(tmp_name):
                os.unlink(tmp_name)
            raise
    except Exception as exc:
        print(f"gerbv-shim: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
