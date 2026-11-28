#!/usr/bin/env python3
"""
Générateur de fonds d'écran KDE Plasma 6 pour la carte "Un fond qui parle de vous." :
- illustration : applique le fond 4K illustré NotrePetitUnivers
- duo          : crée un fondu harmonieux de 2 photos souvenirs (teinté prune velouté)
- mosaic       : crée une mosaïque éditoriale de vos souvenirs (teintée prune velouté)
"""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path
from typing import List


def collect_souvenir_images() -> List[Path]:
    exts = {".jpg", ".jpeg", ".png", ".webp"}
    folders = [
        Path.home() / "Images" / "Nos souvenirs",
        Path.home() / "Pictures" / "Nos souvenirs",
        Path.home() / "Images",
    ]
    found: List[Path] = []
    seen: set[str] = set()
    for folder in folders:
        if not folder.is_dir():
            continue
        for p in sorted(folder.iterdir(), key=lambda x: x.stat().st_mtime, reverse=True):
            if p.is_file() and p.suffix.lower() in exts:
                rp = str(p.resolve())
                if rp not in seen:
                    seen.add(rp)
                    found.append(p)
        if len(found) >= 6:
            break
    return found


def apply_wallpaper(path: Path) -> None:
    if not path.exists():
        return
    subprocess.run(
        ["plasma-apply-wallpaperimage", str(path)],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def build_duo_wallpaper(images: List[Path], out_path: Path) -> Path:
    from PIL import Image, ImageOps

    W, H = 1920, 1080
    img1 = ImageOps.fit(Image.open(images[0]).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)
    img2_src = images[1] if len(images) > 1 else images[0]
    img2 = ImageOps.fit(Image.open(img2_src).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (W, H), (30, 26, 38, 255))
    canvas.paste(img1, (0, 0))

    # Fondu doux central entre les deux photos
    blend_w = 240
    mask = Image.new("L", img2.size, 255)
    pixels = mask.load()
    for x in range(blend_w):
        alpha = int(255 * (x / float(blend_w)))
        for y in range(H):
            pixels[x, y] = alpha
    canvas.paste(img2, (W // 2 - 120, 0), mask)

    # Voile prune velouté pour garder la lisibilité parfaite des widgets Toi & moi
    tint = Image.new("RGBA", (W, H), (36, 25, 39, 145))
    final = Image.alpha_composite(canvas, tint).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "JPEG", quality=92)
    return out_path


def build_mosaic_wallpaper(images: List[Path], out_path: Path) -> Path:
    from PIL import Image, ImageOps

    W, H = 1920, 1080
    cols, rows = 3, 2
    cw, ch = W // cols, H // rows
    canvas = Image.new("RGBA", (W, H), (30, 26, 38, 255))

    for i in range(cols * rows):
        src = images[i % len(images)]
        tile = ImageOps.fit(Image.open(src).convert("RGBA"), (cw, ch), method=Image.Resampling.LANCZOS)
        gx = (i % cols) * cw
        gy = (i // cols) * ch
        canvas.paste(tile, (gx, gy))

    tint = Image.new("RGBA", (W, H), (34, 24, 38, 155))
    final = Image.alpha_composite(canvas, tint).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "JPEG", quality=92)
    return out_path


def main() -> int:
    mode = (sys.argv[1] if len(sys.argv) > 1 else "illustration").strip().lower()
    explicit_files = [Path(a.replace("file://", "")) for a in sys.argv[2:] if Path(a.replace("file://", "")).is_file()]
    data_home = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share"))
    babe_dir = data_home / "babe-kde"
    illus_wp = data_home / "wallpapers" / "NotrePetitUnivers" / "contents" / "images" / "3840x2160.svg"

    if mode == "illustration":
        apply_wallpaper(illus_wp)
        print("illustration")
        return 0

    images = explicit_files if explicit_files else collect_souvenir_images()
    if not images:
        apply_wallpaper(illus_wp)
        print("no_photos")
        return 0

    if mode == "duo":
        out = build_duo_wallpaper(images, babe_dir / "wallpaper-duo.jpg")
        apply_wallpaper(out)
        print("duo")
        return 0

    if mode == "mosaic":
        out = build_mosaic_wallpaper(images, babe_dir / "wallpaper-mosaic.jpg")
        apply_wallpaper(out)
        print("mosaic")
        return 0

    apply_wallpaper(illus_wp)
    print("illustration")
    return 0


if __name__ == "__main__":
    sys.exit(main())
