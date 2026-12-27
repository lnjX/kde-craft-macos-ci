#!/bin/bash
# usage: run-app.sh <app bundle> <out dir> <seconds>
# Starts the app offscreen and with the normal platform plugin, checks that it keeps
# running, records output, a screenshot and leftover references to the Craft root.
app=$1 out=$2 secs=${3:-30}
mkdir -p "$out"
exe="$app/Contents/MacOS/$(defaults read "$app/Contents/Info.plist" CFBundleExecutable)"
echo "executable: $exe"
status=0

{
    echo "--- non-system, non-bundle library references"
    find "$app" -type f \( -perm -111 -o -name "*.dylib" -o -name "*.so" \) | while read -r f; do
        file "$f" | grep -q Mach-O || continue
        id=$(otool -D "$f" | tail -n +2)
        otool -L "$f" | tail -n +2 | awk '{print $1}' | grep -vxF "${id:-//none//}" \
            | grep -vE "^(/usr/lib/|/System/|@rpath|@executable_path|@loader_path)" \
            | sed "s|^|$f: |"
        # bundle-relative references must exist in the bundle
        otool -L "$f" | tail -n +2 | awk '{print $1}' | grep "^@executable_path/" | while read -r ref; do
            [ -e "$(dirname "$exe")/${ref#@executable_path/}" ] || echo "$f: MISSING $ref"
        done
    done
} > "$out/library-refs.txt" 2>&1
if [ -s "$out/library-refs.txt" ] && grep -q ": " "$out/library-refs.txt"; then
    echo "::warning::library references outside the bundle, see library-refs.txt"
    head -20 "$out/library-refs.txt"
fi

run() {
    local name=$1; shift
    env QT_MESSAGE_PATTERN="[%{time process}] %{if-category}%{category}: %{endif}%{message}%{if-warning}
    %{backtrace depth=40 separator=\"
    \"}%{endif}" "$@" "$exe" > "$out/$name.log" 2>&1 &
    local pid=$! t=0
    while kill -0 $pid 2>/dev/null && [ $t -lt "$secs" ]; do sleep 1; t=$((t+1)); done
    if kill -0 $pid 2>/dev/null; then
        [ "$name" = cocoa ] && screencapture -x "$out/screenshot.png"
        echo "$name: sending SIGTERM after ${secs}s (process time of the log messages)"
        kill $pid; sleep 5; kill -9 $pid 2>/dev/null
        echo "$name: still running after ${secs}s (ok)"
    else
        wait $pid; local rc=$?
        echo "::error::$name: exited after ${t}s with code $rc"
        status=1
        if [ $rc -gt 128 ]; then
            echo "--- $name: backtrace (lldb)"
            env "$@" lldb -b -o run -k "thread backtrace all -c 40" -k "kill" -- "$exe" > "$out/$name-lldb.log" 2>&1
            sed -n '/stop reason/,$p' "$out/$name-lldb.log" | grep -E "stop reason|frame #" | head -60
        fi
    fi
    grep -iE "error|warning|not installed|cannot|failed|library not loaded|qrc:" "$out/$name.log" | head -40
}

# GStreamer: bundled plugins and why plugins fail to load
{
    echo "--- Contents/PlugIns"; ls "$app/Contents/PlugIns"
    echo "--- Contents/PlugIns/gstreamer"; ls -la "$app/Contents/PlugIns/gstreamer" 2>&1
    for f in "$app"/Contents/PlugIns/gstreamer/*qml6* "$app"/Contents/PlugIns/gstreamer/*opengl*; do
        [ -e "$f" ] && { echo "--- otool -L $f"; otool -L "$f"; }
    done
} > "$out/gstreamer-plugins.txt" 2>&1
env QT_QPA_PLATFORM=offscreen GST_DEBUG=GST_PLUGIN_LOADING:5,GST_REGISTRY:4 "$exe" > "$out/gstreamer-debug.log" 2>&1 &
gpid=$!; sleep 15; kill $gpid 2>/dev/null; wait $gpid 2>/dev/null
grep -iE "qml6|opengl|failed|error" "$out/gstreamer-debug.log" | head -40

run offscreen QT_QPA_PLATFORM=offscreen QT_LOGGING_RULES="qt.qpa.*=false"
run cocoa
exit $status
