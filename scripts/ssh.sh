#!/bin/bash
# Opens a tmate session that only accepts the workflow actor's GitHub SSH keys,
# posts the connection string as comment on issue $1 and waits until
# /tmp/continue exists, the session ends, or $2 minutes have passed.
set -e
issue=$1 minutes=${2:-45}
command -v tmate > /dev/null || brew install tmate > /dev/null
curl -sf "https://github.com/$GITHUB_ACTOR.keys" > /tmp/authorized_keys
[ -s /tmp/authorized_keys ] || { echo "no keys for $GITHUB_ACTOR"; exit 1; }
tmate -a /tmp/authorized_keys -S /tmp/tmate.sock new-session -d
tmate -S /tmp/tmate.sock wait tmate-ready
conn=$(tmate -S /tmp/tmate.sock display -p '#{tmate_ssh}')
gh issue comment "$issue" --repo "$GITHUB_REPOSITORY" --body "run $GITHUB_RUN_ID job $GITHUB_JOB ($RUNNER_ARCH): \`$conn\`"
echo "connect: $conn (keys of $GITHUB_ACTOR only)"
end=$(( $(date +%s) + minutes * 60 ))
while [ ! -e /tmp/continue ] && tmate -S /tmp/tmate.sock has-session 2> /dev/null && [ "$(date +%s)" -lt $end ]; do
    sleep 10
done
tmate -S /tmp/tmate.sock kill-server 2> /dev/null || true
