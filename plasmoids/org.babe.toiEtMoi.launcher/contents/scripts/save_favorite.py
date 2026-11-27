#!/usr/bin/env python3
"""Enregistre la photo préférée du menu KDE dans ~/.local/share/babe-kde/state.json."""

import json
import os
import sys
from pathlib import Path

if len(sys.argv) < 2:
    sys.exit(0)

clean_path = sys.argv[1].replace("file://", "")
state_path = Path(os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))) / "babe-kde" / "state.json"
state_path.parent.mkdir(parents=True, exist_ok=True)

data = {}
if state_path.exists():
    try:
        data = json.loads(state_path.read_text("utf-8"))
    except Exception:
        data = {}

data["favoritePhoto"] = {
    "id": f"menu-fav-{abs(hash(clean_path))}",
    "localPath": clean_path,
    "caption": "Notre photo préférée",
    "source": "local",
    "isFavorite": True,
}
state_path.write_text(json.dumps(data, ensure_ascii=False, indent=2), "utf-8")
