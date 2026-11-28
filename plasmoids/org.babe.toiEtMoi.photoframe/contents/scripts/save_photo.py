#!/usr/bin/env python3
"""Copie une ou plusieurs photos choisies depuis le bureau dans ~/Images/Nos souvenirs et met à jour state.json."""

import hashlib
import json
import os
import shutil
import sys
from pathlib import Path

if len(sys.argv) < 2:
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
for arg in sys.argv[1:]:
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
        "dateLabel": "Nos souvenirs",
    })

st["photos"] = photos
state_path.write_text(json.dumps(st, ensure_ascii=False, indent=2), "utf-8")
