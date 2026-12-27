#!/bin/bash
# Samples test processes that run longer than $1 seconds, writes into $2.
limit=$1 out=$2
mkdir -p "$out"
secs() {
    awk -v t="$1" 'BEGIN { d = 0; if (index(t, "-")) { split(t, a, "-"); d = a[1]; t = a[2] } n = split(t, p, ":"); s = 0; for (i = 1; i <= n; i++) s = s * 60 + p[i]; print d * 86400 + s }'
}
while true; do
    sleep 15
    ps -axo pid=,ppid=,etime=,command= | while read -r pid ppid etime cmd; do
        case "$cmd" in *tst_*|*gst-plugin-scanner*) ;; *) continue ;; esac
        [ "$(secs "$etime")" -gt "$limit" ] || continue
        f="$out/hang-$pid.txt"
        [ -e "$f" ] && continue
        {
            echo "pid=$pid ppid=$ppid etime=$etime"
            echo "cmd: $cmd"
            echo "parent: $(ps -o command= -p "$ppid")"
            echo "--- lsof"
            sudo lsof -p "$pid" 2>/dev/null | grep -E "PIPE|FIFO|unix|TCP|UDP" | head -30
            echo "--- lldb"
            sudo lldb -p "$pid" --batch -o "thread backtrace all" -o "detach" 2>&1 | head -400
        } > "$f" 2>&1
        sudo sample "$pid" 3 -file "$out/sample-$pid.txt" > /dev/null 2>&1
        echo "::warning::hanging process $pid: $cmd (see $f)"
    done
done
