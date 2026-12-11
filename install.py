"""Install the local add-on or update it from Luttinen's GitHub release."""
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import urllib.request
import zipfile
from datetime import datetime

ROOT = Path(__file__).resolve().parent
FILES = ("Beeline_Video.toc", "Video.lua", "Links.lua")
API = "https://api.github.com/repos/Luttinen/beeline-quest-video/releases/latest"


def game_folder():
    default = Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)")) / "World of Warcraft" / "_forever_"
    value = os.environ.get("WOW_FOREVER_DIR")
    if not value and not (default / "Interface" / "AddOns").is_dir():
        value = input("WoW _forever_ folder: ").strip().strip('"')
    game = Path(value) if value else default
    if game.name.lower() != "_forever_" or not (game / "Interface" / "AddOns").is_dir():
        raise ValueError("Select the _forever_ folder containing Interface/AddOns.")
    return game


def release_files():
    with urllib.request.urlopen(API, timeout=20) as response:
        release = json.load(response)
    asset = next(a for a in release["assets"] if a["name"] == "Beeline_Video.zip")
    url = asset["browser_download_url"]
    if not url.startswith("https://github.com/Luttinen/beeline-quest-video/releases/download/"):
        raise ValueError("Unexpected release URL")
    with urllib.request.urlopen(url, timeout=40) as response:
        data = response.read(2_000_001)
    if len(data) > 2_000_000 or asset.get("digest") != "sha256:" + hashlib.sha256(data).hexdigest():
        raise ValueError("GitHub release checksum mismatch")
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        result = {}
        for name in FILES:
            entry = archive.getinfo("Beeline_Video/" + name)
            if entry.file_size > 1_000_000:
                raise ValueError("Unexpected file size")
            result[name] = archive.read(entry)
        return result


def install(game, files):
    addons = game / "Interface" / "AddOns"
    target = addons / "Beeline_Video"
    backup = game / "BeelineVideoBackups" / datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    with tempfile.TemporaryDirectory(dir=addons) as temp:
        stage = Path(temp) / "Beeline_Video"
        if target.exists():
            if target.is_symlink() or os.path.realpath(target) != str(target.resolve()) or any(p.is_symlink() or (p.stat().st_file_attributes & 1024) for p in [target, *target.rglob("*")]):
                raise ValueError("Linked add-on folder. Use a regular folder.")
            shutil.copytree(target, stage)
        else:
            stage.mkdir()
        for name, data in files.items():
            dest = stage / name
            if name != "Links.lua" or not dest.exists():
                dest.write_bytes(data)
        if target.exists():
            backup.parent.mkdir(exist_ok=True)
            target.rename(backup)
        try:
            stage.rename(target)
        except OSError:
            if backup.exists():
                backup.rename(target)
            raise
    print("Installed:", target)
    if backup.exists():
        print("Previous version:", backup)
    if not (addons / "Beeline" / "Beeline.toc").exists():
        print("Install Beeline by noopz from CurseForge before starting WoW.")


if __name__ == "__main__":
    try:
        update = "--update" in sys.argv
        files = release_files() if update else {n: (ROOT / "Beeline_Video" / n).read_bytes() for n in FILES}
        install(game_folder(), files)
    except Exception as error:
        sys.exit("Installation stopped: " + str(error))
