#!/usr/bin/env bash
# Runs the simulator build: render bench with notes held, then Studio on the simulator's audio with a virtual MIDI
# keyboard playing, then the same app in the background behind Settings.
set -euo pipefail
app=$1; id=dev.wirescape.app; mkdir -p shots
device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
all=[(r,d) for r,ds in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in ds if d["name"].startswith("iPhone")]
print(sorted(all,key=lambda x:x[0])[-1][1]["udid"])')
xcrun simctl boot "$device"; xcrun simctl bootstatus "$device" -b | tail -1
xcrun simctl install "$device" "$app"
SIMCTL_CHILD_WS_BENCH=1 xcrun simctl launch --console-pty "$device" $id > bench.log 2>&1 || true
cat bench.log
# Enables the virtual keyboard as Studio's MIDI switch would; the app logs status and telemetry every 5 s.
eval_js='if (!window.__trial) { window.__trial = 1; window.__ids = new Set();
  window.wirescape.onMessage(m => { for (const d of m.midiDevices ?? m.status?.midi?.devices ?? [])
    if (/Trial Keys/.test(d.name) && !d.enabled && !window.__ids.has(d.id)) { window.__ids.add(d.id);
      window.wirescape.send({ v: 0, id: "trial" + window.__ids.size, type: "setMidiEnabled", deviceId: d.id, on: true }); } }); }
  const bar = document.querySelector(".topbar").getBoundingClientRect();
  return JSON.stringify({ w: innerWidth, h: innerHeight, topbarTop: bar.top, fps: window.__wirescapeTest?.fps?.() })'
env SIMCTL_CHILD_WS_TRIAL=1 "SIMCTL_CHILD_WS_EVAL=$eval_js" \
  xcrun simctl launch --console-pty "$device" $id > studio.log 2>&1 &
sleep 30; xcrun simctl io "$device" screenshot shots/playing.png
echo "--- background from here" >> studio.log
xcrun simctl launch "$device" com.apple.Preferences; sleep 20
xcrun simctl io "$device" screenshot shots/background.png
echo "--- foreground again" >> studio.log
xcrun simctl launch "$device" $id; sleep 12
xcrun simctl io "$device" screenshot shots/back.png
cut -c1-1200 studio.log
