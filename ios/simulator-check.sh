#!/usr/bin/env bash
# Runs the simulator build: render bench, then Studio with null audio, then with the simulator's audio.
set -euo pipefail
app=$1; id=dev.wirescape.app; mkdir -p shots
device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
all=[(r,d) for r,ds in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in ds if d["name"].startswith("iPhone")]
print(sorted(all,key=lambda x:x[0])[-1][1]["udid"])')
xcrun simctl boot "$device"; xcrun simctl bootstatus "$device" -b | tail -1
xcrun simctl install "$device" "$app"
launch() { # seconds, log, env...
  local seconds=$1 log=$2; shift 2
  xcrun simctl terminate "$device" $id 2>/dev/null || true
  env "$@" xcrun simctl launch --console-pty "$device" $id > "$log" 2>&1 & local pid=$!
  for ((i = 0; i < seconds; ++i)); do kill -0 $pid 2>/dev/null || break; sleep 1; done
}
launch 300 bench.log SIMCTL_CHILD_WS_BENCH=1; cat bench.log
probe='return JSON.stringify({w:innerWidth, h:innerHeight, dpr:devicePixelRatio, ua:navigator.userAgent, text:document.body.innerText.slice(0,500)})'
for mode in null real; do
  if [ $mode = null ]; then extra=SIMCTL_CHILD_WS_NULL_AUDIO=1; else extra=X=1; fi
  launch 45 studio-$mode.log $extra "SIMCTL_CHILD_WS_EVAL=$probe"
  xcrun simctl io "$device" screenshot shots/$mode.png
  cat studio-$mode.log
done
