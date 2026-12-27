# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
"""Maintains Craft's local binary cache of the packages missing in KDE's cache.

cache.py <dir> prune    drops QXmpp if its master has changed (Craft only compares the version "master")
cache.py <dir> check    sets the step output "changed" if packages were added or dropped
"""
import json, os, pathlib, shutil, subprocess, sys

cache, action = pathlib.Path(sys.argv[1]), sys.argv[2]
cache.mkdir(parents=True, exist_ok=True)
state = cache.with_name(cache.name + "-before.json")
archives = sorted(p.relative_to(cache).as_posix() for p in cache.rglob("*.7z"))

if action == "prune":
    state.write_text(json.dumps(archives))
    url = "https://invent.kde.org/libraries/qxmpp.git"
    rev = subprocess.run(["git", "ls-remote", url, "refs/heads/master"], check=True, capture_output=True, text=True).stdout.split()[0]
    rev_file = cache / "qxmpp-rev.txt"
    if not rev_file.exists() or rev_file.read_text() != rev:
        print("QXmpp will be built from", rev)
        for d in [d for d in cache.rglob("qxmpp") if d.is_dir()]:
            shutil.rmtree(d)
        for f in cache.rglob("manifest*.json"):
            manifest = json.loads(f.read_text())
            for compiler, packages in manifest["packages"].items():
                manifest["packages"][compiler] = [p for p in packages if p["name"] != "qt-libs/qxmpp"]
            f.write_text(json.dumps(manifest, indent=2))
        rev_file.write_text(rev)
else:
    changed = archives != json.loads(state.read_text())
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        out.write(f"changed={str(changed).lower()}\n")
    print("changed:", changed)

print("cached packages:", *sorted(p.relative_to(cache).as_posix() for p in cache.rglob("*.7z")), sep="\n  ")
