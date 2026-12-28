#!/bin/bash
# Mirrors KDE's .craft_macos_base GitLab template (sysadmin/craft-ci) without signing.
# usage: craft.sh setup <project> <git-url> <ref> <platform>
#        craft.sh <craft args...>      (after setup, runs craftmaster -c <args>)
set -eo pipefail
W="${CRAFT_WORK:-$GITHUB_WORKSPACE/work}"

cm() {
    python3 "$W/craftmaster/CraftMaster.py" --config "$W/CraftConfig.ini" \
        --config-override "$W/src/.craft.ini" --target "$(cat "$W/platform")" "$@"
}

if [ "$1" = setup ]; then
    project=$2 url=$3 ref=$4 platform=$5
    mkdir -p "$W" && cd "$W"
    echo "$platform" > platform
    echo "$project" > project
    git clone -q https://invent.kde.org/packaging/craftmaster.git --branch=master
    git clone -q https://invent.kde.org/sysadmin/craft-ci.git --depth=1
    git clone -q "$url" src
    git -C src checkout -q "$ref"
    git -C src log -1 --oneline
    touch src/.craft.ini
    # take KDE's CI config, but without code signing and with local download dir
    python3 - "$platform" <<'PY'
import os, re, sys
s = open("craft-ci/qt6/CraftConfig.ini").read()
s = re.sub(r"(?m)^CodeSigning/Enabled\s*=.*$", "CodeSigning/Enabled = False", s)
s = re.sub(r"(?m)^CodeSigning/MacCustomSignCommand\s*=.*$", "", s)
s = re.sub(r"(?m)^ContinuousIntegration/UpdateRepository\s*=.*$", "ContinuousIntegration/UpdateRepository = False", s)
s = re.sub(r"(?m)^Paths/DownloadDir\s*=\s*/Users/gitlab/.*$", "Paths/DownloadDir = ${Variables:Root}/../craft-downloads/", s)
# packages built here with --create-cache, cached by the workflow
s, n = re.subn(r"(?m)^Packager/CacheDir\s*=.*$", "Packager/CacheDir = " + os.environ["GITHUB_WORKSPACE"] + "/craft-binary", s)
assert n == 1, "Packager/CacheDir not found"
open("CraftConfig.ini", "w").write(s)
PY
    cm --setup
    cm -c -i --options virtual.ignored=True --update craft
    # optional local blueprint changes, e.g. to test fixes before upstreaming
    if [ -n "$BLUEPRINT_PATCH" ] && [ -f "$GITHUB_WORKSPACE/patches/$BLUEPRINT_PATCH" ]; then
        bp=$(find "$W/blueprints" "$W/$platform/etc/blueprints" -maxdepth 2 -type d -name "craft-blueprints-kde" 2>/dev/null | head -1)
        echo "applying patches/$BLUEPRINT_PATCH in $bp"
        git -C "$bp" apply -v "$GITHUB_WORKSPACE/patches/$BLUEPRINT_PATCH"
    fi
    exit 0
fi

cd "$W"
if [ "$1" = get ]; then
    cm -c -q --get "$2" "$3"
    exit 0
fi
cm -c "$@"
