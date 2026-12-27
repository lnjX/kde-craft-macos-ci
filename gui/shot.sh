#!/bin/bash
# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
# Takes a screenshot and pushes it to the branch shots-$GITHUB_RUN_ID: shot.sh <name>
S=$HOME/gui/shots
screencapture -x /tmp/shot.png
sips -s format jpeg -s formatOptions 70 /tmp/shot.png --out "$S/$1.jpg" > /dev/null
cd "$S" && git add "$1.jpg" && git commit -qm "$1" && git push -q origin "HEAD:shots-$GITHUB_RUN_ID" && echo "pushed $1"
