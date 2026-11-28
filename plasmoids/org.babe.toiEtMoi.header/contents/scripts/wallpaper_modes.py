#!/usr/bin/env python3
"""
Gestionnaire persistant de fonds d'écran avec distinction Moi (p1 / J1) & Elle (p2 / J2)
+ Sélecteur natif kdialog (100% fiable sous Wayland)
+ Extraction automatique de la palette de couleurs KDE depuis vos photos (ToiEtMoi.colors dynamique)
"""

from __future__ import annotations

import colorsys
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Tuple


DATA_HOME = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share"))
BABE_DIR = DATA_HOME / "babe-kde"
CFG_FILE = BABE_DIR / "wallpaper-photos.json"
PALETTE_FILE = BABE_DIR / "theme-palette.json"
ILLUS_WP = DATA_HOME / "wallpapers" / "NotrePetitUnivers" / "contents" / "images" / "3840x2160.png"
COLORS_PATH = DATA_HOME / "color-schemes" / "ToiEtMoi.colors"
THEME_COLORS_PATH = DATA_HOME / "plasma" / "desktoptheme" / "ToiEtMoi" / "colors"


def collect_souvenir_images() -> List[str]:
    exts = {".jpg", ".jpeg", ".png", ".webp"}
    folders = [
        Path.home() / "Images" / "Nos souvenirs",
        Path.home() / "Pictures" / "Nos souvenirs",
    ]
    found: List[str] = []
    seen: set[str] = set()
    for folder in folders:
        if not folder.is_dir():
            continue
        for p in sorted(folder.iterdir(), key=lambda x: x.stat().st_mtime, reverse=True):
            if p.is_file() and p.suffix.lower() in exts:
                rp = str(p.resolve())
                if rp not in seen:
                    seen.add(rp)
                    found.append(rp)
        if len(found) >= 12:
            break
    return found


def load_config() -> Dict[str, Any]:
    BABE_DIR.mkdir(parents=True, exist_ok=True)
    if CFG_FILE.exists():
        try:
            data = json.loads(CFG_FILE.read_text("utf-8"))
            if "p1" in data or "p2" in data:
                p1 = [p for p in data.get("p1", []) if Path(p).is_file()]
                p2 = [p for p in data.get("p2", []) if Path(p).is_file()]
                return {"mode": data.get("mode", "illustration"), "p1": p1, "p2": p2}
            legacy = [p for p in data.get("photos", []) if Path(p).is_file()]
            return {"mode": data.get("mode", "illustration"), "p1": [], "p2": legacy}
        except Exception:
            pass
    return {"mode": "illustration", "p1": [], "p2": collect_souvenir_images()}


def save_config(cfg: Dict[str, Any]) -> None:
    BABE_DIR.mkdir(parents=True, exist_ok=True)
    CFG_FILE.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), "utf-8")


def palette_to_json_dict(pal: Dict[str, Tuple[int, int, int]]) -> Dict[str, str]:
    return {
        "cardBg": hex_str(pal["viewBg"]),
        "cardBgAlt": hex_str(pal["windowBg"]),
        "cardBorder": hex_str(pal["buttonAlt"]),
        "pillBg": hex_str(pal["buttonBg"]),
        "pillHover": hex_str(pal["buttonAlt"]),
        "accent": hex_str(pal["accent"]),
        "accentHover": hex_str(pal["accentAlt"]),
        "accentText": hex_str(pal["darkText"]),
        "textPrimary": "#FAF5F7",
        "textSecondary": hex_str(pal["inactive"]),
        "windowBg": hex_str(pal["windowBg"]),
        "headerBg": hex_str(pal["headerBg"]),
        "buttonBg": hex_str(pal["buttonBg"]),
    }


def load_saved_palette_dict() -> Dict[str, str]:
    if PALETTE_FILE.exists():
        try:
            data = json.loads(PALETTE_FILE.read_text("utf-8"))
            if isinstance(data, dict) and "cardBg" in data and "accent" in data:
                return data
        except Exception:
            pass
    return palette_to_json_dict(default_plum_palette())


def build_response(cfg: Dict[str, Any], status: str = "ok", palette: Dict[str, str] | None = None) -> Dict[str, Any]:
    combined: List[Dict[str, Any]] = []
    p1 = cfg.get("p1", [])
    p2 = cfg.get("p2", [])
    for idx, p in enumerate(p1):
        combined.append({"path": p, "owner": "p1", "isPrimary": idx == 0})
    for idx, p in enumerate(p2):
        combined.append({"path": p, "owner": "p2", "isPrimary": idx == 0})
    return {
        "mode": cfg.get("mode", "illustration"),
        "p1": p1,
        "p2": p2,
        "photos": combined,
        "palette": palette if palette is not None else load_saved_palette_dict(),
        "status": status,
    }


def apply_wallpaper(path: Path) -> None:
    if not path.exists():
        return
    subprocess.run(
        ["plasma-apply-wallpaperimage", str(path)],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def rgb_str(rgb: Tuple[int, int, int]) -> str:
    return f"{rgb[0]},{rgb[1]},{rgb[2]}"


def hex_str(rgb: Tuple[int, int, int]) -> str:
    return f"#{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}"


def hsv_to_rgb255(h: float, s: float, v: float) -> Tuple[int, int, int]:
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0.0, min(1.0, s)), max(0.0, min(1.0, v)))
    return int(round(r * 255)), int(round(g * 255)), int(round(b * 255))


def extract_palette_from_image(img_path: Path) -> Dict[str, Tuple[int, int, int]]:
    """Extrait une palette sombre veloutée + accent pastel lisible depuis une image réelle."""
    from PIL import Image

    im = Image.open(img_path).convert("RGB").resize((96, 96))
    quant = im.quantize(colors=8, method=Image.Quantize.MEDIANCUT).convert("RGB")
    colors = quant.getcolors(96 * 96) or []
    colors.sort(key=lambda x: x[0], reverse=True)

    # Choisit la couleur la plus expressive (saturation raisonnable) pour l'accent & la teinte de base
    best_hue = 0.92  # rose-prune par défaut
    best_score = -1.0
    for count, (r, g, b) in colors:
        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        score = count * (0.35 + s * 1.6) * (0.4 + v)
        if score > best_score and v > 0.12:
            best_score = score
            best_hue = h

    return {
        "accent": hsv_to_rgb255(best_hue, 0.32, 0.93),
        "accentAlt": hsv_to_rgb255(best_hue, 0.36, 0.85),
        "windowBg": hsv_to_rgb255(best_hue, 0.28, 0.17),
        "windowAlt": hsv_to_rgb255(best_hue, 0.28, 0.21),
        "viewBg": hsv_to_rgb255(best_hue, 0.26, 0.14),
        "viewAlt": hsv_to_rgb255(best_hue, 0.27, 0.18),
        "headerBg": hsv_to_rgb255(best_hue, 0.30, 0.21),
        "headerAlt": hsv_to_rgb255(best_hue, 0.30, 0.25),
        "buttonBg": hsv_to_rgb255(best_hue, 0.30, 0.24),
        "buttonAlt": hsv_to_rgb255(best_hue, 0.30, 0.28),
        "inactive": hsv_to_rgb255(best_hue, 0.14, 0.75),
        "darkText": hsv_to_rgb255(best_hue, 0.32, 0.14),
    }


def default_plum_palette() -> Dict[str, Tuple[int, int, int]]:
    return {
        "accent": (234, 181, 202),
        "accentAlt": (222, 163, 187),
        "windowBg": (39, 30, 45),
        "windowAlt": (48, 37, 54),
        "viewBg": (33, 25, 38),
        "viewAlt": (43, 33, 48),
        "headerBg": (47, 36, 52),
        "headerAlt": (56, 42, 61),
        "buttonBg": (54, 41, 60),
        "buttonAlt": (64, 48, 70),
        "inactive": (196, 174, 186),
        "darkText": (35, 25, 38),
    }


def apply_kde_color_scheme(pal: Dict[str, Tuple[int, int, int]]) -> None:
    """Écrit ToiEtMoi.colors avec la palette extraite et l'applique immédiatement aux fenêtres KDE."""
    acc = rgb_str(pal["accent"])
    acc_alt = rgb_str(pal["accentAlt"])
    win_bg = rgb_str(pal["windowBg"])
    win_alt = rgb_str(pal["windowAlt"])
    view_bg = rgb_str(pal["viewBg"])
    view_alt = rgb_str(pal["viewAlt"])
    hdr_bg = rgb_str(pal["headerBg"])
    hdr_alt = rgb_str(pal["headerAlt"])
    btn_bg = rgb_str(pal["buttonBg"])
    btn_alt = rgb_str(pal["buttonAlt"])
    inact = rgb_str(pal["inactive"])
    dark_txt = rgb_str(pal["darkText"])

    content = f"""[ColorEffects:Disabled]
Color=68,54,72
ColorAmount=0.35
ColorEffect=2
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color={win_alt}
ColorAmount=0.06
ColorEffect=0
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

[Colors:Button]
BackgroundAlternate={btn_alt}
BackgroundNormal={btn_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[Colors:Complementary]
BackgroundAlternate={win_alt}
BackgroundNormal={view_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[Colors:Header]
BackgroundAlternate={hdr_alt}
BackgroundNormal={hdr_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[Colors:Selection]
BackgroundAlternate={acc_alt}
BackgroundNormal={acc}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={dark_txt}
ForegroundInactive={btn_bg}
ForegroundLink={dark_txt}
ForegroundNegative=140,35,62
ForegroundNeutral=130,85,20
ForegroundNormal={dark_txt}
ForegroundPositive=25,95,70
ForegroundVisited=68,45,95

[Colors:Tooltip]
BackgroundAlternate={btn_bg}
BackgroundNormal={win_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[Colors:View]
BackgroundAlternate={view_alt}
BackgroundNormal={view_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[Colors:Window]
BackgroundAlternate={win_alt}
BackgroundNormal={win_bg}
DecorationFocus={acc}
DecorationHover={acc}
ForegroundActive={acc}
ForegroundInactive={inact}
ForegroundLink={acc}
ForegroundNegative=235,111,146
ForegroundNeutral=246,193,119
ForegroundNormal=252,243,247
ForegroundPositive=163,217,184
ForegroundVisited=205,176,232

[General]
ColorScheme=ToiEtMoi
Name=Toi & moi · Notre petit univers
shadeSortColumn=true

[KDE]
contrast=4

[WM]
activeBackground={hdr_bg}
activeBlend={acc}
activeForeground=252,243,247
inactiveBackground={view_bg}
inactiveBlend={inact}
inactiveForeground={inact}
"""
    COLORS_PATH.parent.mkdir(parents=True, exist_ok=True)
    COLORS_PATH.write_text(content, encoding="utf-8")
    # Supprime le fichier colors statique du desktoptheme pour que Plasma suive ToiEtMoi.colors en temps réel
    try:
        if THEME_COLORS_PATH.exists():
            THEME_COLORS_PATH.unlink()
    except Exception:
        pass

    pal_dict = palette_to_json_dict(pal)
    PALETTE_FILE.parent.mkdir(parents=True, exist_ok=True)
    PALETTE_FILE.write_text(json.dumps(pal_dict, indent=2), encoding="utf-8")

    # Bascule rapide BreezeDark -> ToiEtMoi pour forcer KDE Plasma 6 à recharger immédiatement les nouvelles couleurs
    subprocess.run(["plasma-apply-colorscheme", "BreezeDark"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["plasma-apply-colorscheme", "ToiEtMoi"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return pal_dict


def pick_files_with_kdialog(title: str) -> List[str]:
    start_dir = str(Path.home() / "Images") if (Path.home() / "Images").is_dir() else str(Path.home())
    try:
        res = subprocess.run(
            [
                "kdialog",
                "--title",
                title,
                "--getopenfilename",
                "--multiple",
                "--separate-output",
                start_dir,
                "Images (*.png *.jpg *.jpeg *.webp)",
            ],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode == 0 and res.stdout.strip():
            return [line.strip() for line in res.stdout.splitlines() if line.strip() and Path(line.strip()).is_file()]
    except Exception:
        pass
    return []


def build_duo_wallpaper(left_img: Path, right_img: Path, out_path: Path, pal: Dict[str, Tuple[int, int, int]]) -> Path:
    from PIL import Image, ImageOps

    W, H = 1920, 1080
    img1 = ImageOps.fit(Image.open(left_img).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)
    img2 = ImageOps.fit(Image.open(right_img).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)

    bg = pal["windowBg"]
    canvas = Image.new("RGBA", (W, H), (bg[0], bg[1], bg[2], 255))
    canvas.paste(img1, (0, 0))

    blend_w = 240
    mask = Image.new("L", img2.size, 255)
    # Dégradé horizontal natif en C (Pillow) — ~50x plus rapide que la boucle pixel par pixel en Python
    grad = Image.linear_gradient("L").rotate(90, expand=True).resize((blend_w, H), Image.Resampling.BILINEAR)
    mask.paste(grad, (0, 0))
    canvas.paste(img2, (W // 2 - 120, 0), mask)

    tint = Image.new("RGBA", (W, H), (bg[0], bg[1], bg[2], 125))
    final = Image.alpha_composite(canvas, tint).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "JPEG", quality=92)
    return out_path


def build_mosaic_wallpaper(images: List[Path], out_path: Path, pal: Dict[str, Tuple[int, int, int]]) -> Path:
    from PIL import Image, ImageOps

    W, H = 1920, 1080
    cols, rows = 3, 2
    cw, ch = W // cols, H // rows
    bg = pal["windowBg"]
    canvas = Image.new("RGBA", (W, H), (bg[0], bg[1], bg[2], 255))

    for i in range(cols * rows):
        src = images[i % len(images)]
        tile = ImageOps.fit(Image.open(src).convert("RGBA"), (cw, ch), method=Image.Resampling.LANCZOS)
        canvas.paste(tile, ((i % cols) * cw, (i // cols) * ch))

    tint = Image.new("RGBA", (W, H), (bg[0], bg[1], bg[2], 132))
    final = Image.alpha_composite(canvas, tint).convert("RGB")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "JPEG", quality=92)
    return out_path


def cleanup_old_wallpapers(prefix: str, keep: Path) -> None:
    try:
        for old in BABE_DIR.glob(f"{prefix}*.jpg"):
            if old.resolve() != keep.resolve():
                old.unlink(missing_ok=True)
    except Exception:
        pass


def apply_mode_realtime(cfg: Dict[str, Any], requested_mode: str) -> Tuple[str, Dict[str, str]]:
    """Applique le mode demandé, régénère le fond avec un nom unique (refresh immédiat) et met à jour la palette."""
    p1 = [Path(p) for p in cfg.get("p1", []) if Path(p).is_file()]
    p2 = [Path(p) for p in cfg.get("p2", []) if Path(p).is_file()]

    if requested_mode == "illustration" or (not p1 and not p2):
        cfg["mode"] = "illustration"
        save_config(cfg)
        apply_wallpaper(ILLUS_WP)
        pal_dict = apply_kde_color_scheme(default_plum_palette())
        status = "no_photos" if (requested_mode != "illustration" and not p1 and not p2) else "ok"
        return status, pal_dict

    stamp = int(time.time() * 1000)

    if requested_mode == "duo":
        left_img = p1[0] if p1 else p2[0]
        right_img = p2[0] if p2 else (p1[1] if len(p1) > 1 else p1[0])
        pal = extract_palette_from_image(right_img if p2 else left_img)
        cfg["mode"] = "duo"
        save_config(cfg)
        out = build_duo_wallpaper(left_img, right_img, BABE_DIR / f"wallpaper-duo-{stamp}.jpg", pal)
        cleanup_old_wallpapers("wallpaper-duo-", out)
        apply_wallpaper(out)
        pal_dict = apply_kde_color_scheme(pal)
        return "ok", pal_dict

    # mode == "mosaic"
    interleaved: List[Path] = []
    max_len = max(len(p1), len(p2))
    for i in range(max_len):
        if i < len(p1):
            interleaved.append(p1[i])
        if i < len(p2):
            interleaved.append(p2[i])
    pal = extract_palette_from_image(interleaved[0])
    cfg["mode"] = "mosaic"
    save_config(cfg)
    out = build_mosaic_wallpaper(interleaved, BABE_DIR / f"wallpaper-mosaic-{stamp}.jpg", pal)
    cleanup_old_wallpapers("wallpaper-mosaic-", out)
    apply_wallpaper(out)
    pal_dict = apply_kde_color_scheme(pal)
    return "ok", pal_dict


def main() -> int:
    action = (sys.argv[1] if len(sys.argv) > 1 else "list").strip().lower()
    cfg = load_config()
    p1: List[str] = list(cfg.get("p1", []))
    p2: List[str] = list(cfg.get("p2", []))

    if action == "list":
        print(json.dumps(build_response(cfg), ensure_ascii=False))
        return 0

    if action == "pick":
        owner = (sys.argv[2] if len(sys.argv) > 2 else "p2").strip().lower()
        title = "Choisir mes photos (J1 · Moi)" if owner == "p1" else "Choisir ses photos (J2 · Elle)"
        picked = pick_files_with_kdialog(title)
        pal_dict = None
        if picked:
            target = p1 if owner == "p1" else p2
            other = p2 if owner == "p1" else p1
            for fp in reversed(picked):
                rp = str(Path(fp).resolve())
                if rp in target:
                    target.remove(rp)
                if rp in other:
                    other.remove(rp)
                target.insert(0, rp)
            cfg["p1"], cfg["p2"] = p1[:12], p2[:12]
            save_config(cfg)
            next_mode = cfg.get("mode", "illustration")
            if next_mode == "illustration":
                next_mode = "duo"
            _, pal_dict = apply_mode_realtime(cfg, next_mode)
        print(json.dumps(build_response(cfg, palette=pal_dict), ensure_ascii=False))
        return 0

    if action == "promote":
        target = sys.argv[2].replace("file://", "") if len(sys.argv) > 2 else ""
        if target in p1:
            p1.remove(target)
            p1.insert(0, target)
        elif target in p2:
            p2.remove(target)
            p2.insert(0, target)
        cfg["p1"], cfg["p2"] = p1, p2
        save_config(cfg)
        pal_dict = None
        if cfg.get("mode") in ("duo", "mosaic"):
            _, pal_dict = apply_mode_realtime(cfg, cfg["mode"])
        print(json.dumps(build_response(cfg, palette=pal_dict), ensure_ascii=False))
        return 0

    if action == "toggle":
        target = sys.argv[2].replace("file://", "") if len(sys.argv) > 2 else ""
        if target in p1:
            p1.remove(target)
            p2.insert(0, target)
        elif target in p2:
            p2.remove(target)
            p1.insert(0, target)
        cfg["p1"], cfg["p2"] = p1, p2
        save_config(cfg)
        pal_dict = None
        if cfg.get("mode") in ("duo", "mosaic"):
            _, pal_dict = apply_mode_realtime(cfg, cfg["mode"])
        print(json.dumps(build_response(cfg, palette=pal_dict), ensure_ascii=False))
        return 0

    if action == "remove":
        target = sys.argv[2].replace("file://", "") if len(sys.argv) > 2 else ""
        cfg["p1"] = [p for p in p1 if p != target]
        cfg["p2"] = [p for p in p2 if p != target]
        save_config(cfg)
        pal_dict = None
        if cfg.get("mode") in ("duo", "mosaic"):
            _, pal_dict = apply_mode_realtime(cfg, cfg["mode"])
        print(json.dumps(build_response(cfg, palette=pal_dict), ensure_ascii=False))
        return 0

    if action in ("illustration", "duo", "mosaic"):
        status, pal_dict = apply_mode_realtime(cfg, action)
        print(json.dumps(build_response(cfg, status=status, palette=pal_dict), ensure_ascii=False))
        return 0

    print(json.dumps(build_response(cfg), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
