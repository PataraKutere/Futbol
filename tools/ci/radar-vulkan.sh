#!/usr/bin/env bash
# Execute the real Godot process under a separately managed X server.
# Exit status is authoritative: no timeout/kill is ever accepted as success.
set -euo pipefail
export HOME="${RADAR_HOME:-/tmp/edo-radar-home}"
export XDG_DATA_HOME="$HOME/data" XDG_CACHE_HOME="$HOME/cache" XDG_CONFIG_HOME="$HOME/config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
export VK_ICD_FILENAMES="${RADAR_VULKAN_ICD:-/usr/share/vulkan/icd.d/lvp_icd.json}"
export LD_LIBRARY_PATH="${RADAR_LIBRARY_PATH:-${LD_LIBRARY_PATH:-}}"
# Host exports are not inherited by docker run; configure the renderer inside
# the isolated process. This matches locally proven LLVM19 runtime.
export LP_NUM_THREADS=2
test -s "$VK_ICD_FILENAMES"
# Container has --network none; only loopback is reachable. Use TCP on
# that private loopback to match the verified local X11/Vulkan transport.
# The test's Godot exit code is checked independently of the X server wrapper.
display_file=$(mktemp)
xlog=$(mktemp)
xvfb="${RADAR_XVFB:-Xvfb}"
"$xvfb" -displayfd 3 -screen 0 1280x720x24 -listen tcp -nolisten unix -nolisten local -ac 3>"$display_file" >"$xlog" 2>&1 &
xpid=$!
cleanup() {
  # Only Xvfb may be force-killed here, never Godot. Bound server
  # teardown independently so a stuck wrapper cannot masquerade as a
  # hung engine after the required real Godot exit status.
  kill -TERM "$xpid" 2>/dev/null || true
  for i in {1..20}; do
    if ! kill -0 "$xpid" 2>/dev/null; then break; fi
    sleep 0.1
  done
  if kill -0 "$xpid" 2>/dev/null; then
    kill -KILL "$xpid" 2>/dev/null || true
  fi
  wait "$xpid" 2>/dev/null || true
  rm -f "$display_file" "$xlog"
  echo 'RADAR_XVFB_CLEANUP completed'
}
trap cleanup EXIT
for i in {1..100}; do
  if ! kill -0 "$xpid" 2>/dev/null; then cat "$xlog"; exit 1; fi
  if [[ -s "$display_file" ]]; then break; fi
  sleep 0.1
done
test -s "$display_file" || { cat "$xlog"; exit 1; }
export DISPLAY="127.0.0.1:$(cat "$display_file")"
cd "${RADAR_PROJECT:-/tmp/edo-radar-project}"
godot="${RADAR_GODOT:-/usr/local/bin/godot}"
# Fresh import is part of the isolated environment proof.
timeout --kill-after=10s 180s "$godot" --headless --editor --import --quit 2>&1 | tee "$HOME/import.log"
if grep -E 'SCRIPT ERROR|Parse Error|Failed to load script' "$HOME/import.log"; then exit 1; fi
timeout --kill-after=10s 180s "$godot" --audio-driver Dummy --fixed-fps 60   --rendering-method mobile --rendering-driver vulkan --resolution 1280x720   --script res://tests/render_work_0190.gd -- --render-proof
# Only a genuine normal child exit reaches this marker.
echo 'RADAR_GODOT_EXIT=0'
