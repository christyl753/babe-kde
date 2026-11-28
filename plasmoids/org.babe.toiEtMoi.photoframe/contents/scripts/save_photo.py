#!/usr/bin/env python3
"""Copie une ou plusieurs photos choisies depuis le bureau dans ~/Images/Nos souvenirs avec distinction Moi (p1) / Elle (p2)."""

import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

if len(sys.argv) < 2:
    sys.exit(0)

owner = "p2"
file_args = sys.argv[1:]
if file_args[0] == "pick":
    owner = file_args[1] if len(file_args) > 1 and file_args[1] in ("p1", "p2") else "p2"
    title = "Choisir mes photos (J1 · Moi)" if owner == "p1" else "Choisir ses photos (J2 · Elle)"
    start_dir = str(Path.home() / "Images") if (Path.home() / "Images").is_dir() else str(Path.home())
    res = subprocess.run(
        ["kdialog", "--title", title, "--getopenfilename", "--multiple", "--separate-output", start_dir, "Images (*.png *.jpg *.jpeg *.webp)"],
        capture_output=True, text=True, check=False,
    )
    file_args = [ln.strip() for ln in res.stdout.splitlines() if ln.strip()] if res.returncode == 0 else []
elif file_args[0] in ("p1", "p2"):
    owner = file_args[0]
    file_args = file_args[1:]

if not file_args:
    sys.exit(0)

dest_dir = Path(os.path.expanduser("~/Images/Nos souvenirs"))
dest_dir.mkdir(parents=True, exist_ok=True)
state_path = Path(os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))) / "babe-kde" / "state.json"
state_path.parent.mkdir(parents=True, exist_ok=True)

st = {}
if state_path.exists():
    try:
        st = json.loads(state_path.read_text("utf-8"))
    except Exception:
        st = {}

photos = st.get("photos", [])
for arg in file_args:
    src = Path(arg.replace("file://", ""))
    if not src.is_file():
        continue
    dest = dest_dir / src.name
    if src.resolve() != dest.resolve():
        shutil.copy2(src, dest)
    norm = str(dest.resolve())
    photos = [p for p in photos if p.get("localPath") != norm]
    photos.insert(0, {
        "id": "local-" + hashlib.md5(norm.encode("utf-8")).hexdigest()[:10],
        "localPath": norm,
        "caption": dest.stem.replace("_", " ").replace("-", " "),
        "source": "local",
        "owner": owner,
        "dateLabel": "Nos souvenirs",
    })

st["photos"] = photos
state_path.write_text(json.dumps(st, ensure_ascii=False, indent=2), "utf-8")
