#!/bin/bash
# Opens an upterm SSH session that only accepts the workflow actor's GitHub SSH keys,
# posts the connection command as comment on issue $1 and waits until
# /tmp/continue exists, the session ends, or $2 minutes have passed.
set -e
issue=$1 minutes=${2:-45}
command -v upterm > /dev/null || brew install -q owenthereal/upterm/upterm > /dev/null
command -v tmux > /dev/null || brew install -q tmux > /dev/null
[ -f ~/.ssh/id_ed25519 ] || { mkdir -p ~/.ssh; ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/id_ed25519; }
ssh-keyscan uptermd.upterm.dev 2> /dev/null >> ~/.ssh/known_hosts
tmux new-session -d -s upterm -x 200 -y 50 \
    "upterm host --accept --github-user '$GITHUB_ACTOR' --server ssh://uptermd.upterm.dev:22 -- bash -l"
conn=""
for i in $(seq 30); do
    sleep 2
    conn=$(tmux capture-pane -p -t upterm -S -100 | grep -oE "ssh [^ ]+@uptermd\.upterm\.dev" | head -1)
    [ -n "$conn" ] && break
done
if [ -z "$conn" ]; then
    tmux capture-pane -p -t upterm -S -100
    exit 1
fi
gh issue comment "$issue" --repo "$GITHUB_REPOSITORY" --body "run $GITHUB_RUN_ID job $GITHUB_JOB ($RUNNER_OS $RUNNER_ARCH): \`$conn\`"
echo "connect: $conn (keys of $GITHUB_ACTOR only)"
end=$(( $(date +%s) + minutes * 60 ))
while [ ! -e /tmp/continue ] && tmux has-session -t upterm 2> /dev/null && [ "$(date +%s)" -lt $end ]; do
    sleep 10
done
tmux kill-server 2> /dev/null || true
