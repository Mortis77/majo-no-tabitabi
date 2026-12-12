#!/bin/bash
# shellcheck disable=SC2024   # sudo apt writes its log to a file of the runner's own user
# The painted map for the test and export jobs (docs/systems/ci.md): tools/map/bake.sh paints assets/map/ unless it is
# already complete (restored from the CI cache), then the result is checked.
#   GODOT=<godot binary> tools/ci/map-bake.sh [--log-dir=<dir>]
# Linux (the ubuntu runners, no GPU): the bake draws on the CPU, Mesa's lavapipe (Vulkan) inside Xvfb; Forward+ first,
# the Mobile renderer if Forward+ fails; the Vulkan device and Godot's renderer line go to the log. On a Mac it is
# tools/map/bake.sh as it is (off-screen, tools/godot.sh). Fails unless assets/map/map.json and every tile it lists are
# there.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
LOGS=.tmp/ci
for a in "$@"; do case "$a" in --log-dir=*) LOGS=${a#*=} ;; esac; done
mkdir -p "$LOGS"
LIMIT=2400   # s per attempt: bake.gd's own --timeout, and a hard stop a minute later

check() {
  python3 - <<'PY'
import json, os, sys
d = "assets/map"
try:
    m = json.load(open(os.path.join(d, "map.json"), encoding="utf-8"))
    want = [m["file"] % (li, i, j) for li, lv in enumerate(m["levels"]) for j in range(lv["n"]) for i in range(lv["n"])]
except (OSError, ValueError, KeyError, TypeError) as e:
    sys.exit("[map-ci] assets/map: no usable map.json (%s)" % e)
miss = [f for f in want if not os.path.isfile(os.path.join(d, f))]
if not want or miss:
    sys.exit("[map-ci] assets/map: %d of %d tiles missing %s" % (len(miss), len(want), miss[:3]))
mb = sum(os.path.getsize(os.path.join(d, f)) for f in want) / 1048576
print("[map-ci] assets/map complete: map.json + %d tiles, %.1f MB, levels %s px, baked %s in %.1f s" % (
    len(want), mb, "/".join(str(lv["px"]) for lv in m["levels"]), m.get("baked", "?"), m.get("ms", 0) / 1000))
PY
}

if check 2>/dev/null; then echo "[map-ci] already complete (restored from the cache), no bake"; exit 0; fi

if [ "$(uname -s)" = Linux ]; then
  : "${GODOT:?set GODOT to the Godot binary}"
  sudo apt-get update -q > "$LOGS/map-apt.log" 2>&1
  sudo apt-get install -y -q --no-install-recommends xvfb xauth mesa-vulkan-drivers libvulkan1 vulkan-tools \
    libxcursor1 libxinerama1 libxrandr2 libxi6 libxkbcommon0 >> "$LOGS/map-apt.log" 2>&1 \
    || { tail -20 "$LOGS/map-apt.log"; echo "::error::apt could not install Xvfb and lavapipe"; exit 1; }
  icds=(/usr/share/vulkan/icd.d/lvp_icd.*.json)
  icd=${icds[0]}
  [ -f "$icd" ] || { echo "::error::no lavapipe ICD in /usr/share/vulkan/icd.d"; exit 1; }
  export VK_DRIVER_FILES="$icd" VK_ICD_FILENAMES="$icd"   # lavapipe only, whatever else mesa installed
  echo "[map-ci] Vulkan ICD $icd, $(dpkg-query -W -f '${Package} ${Version}' mesa-vulkan-drivers)"
  vulkaninfo --summary 2>/dev/null | grep -E '^[[:space:]]*(apiVersion|deviceType|deviceName|driverInfo)[[:space:]]*=' | sed -E 's/^[[:space:]]*/[map-ci] vulkaninfo: /'
  METHODS=(forward_plus mobile)
else
  METHODS=(project)
fi

ok=""
for method in "${METHODS[@]}"; do
  rm -rf assets/map
  log="$LOGS/map-bake-$method.log"
  t0=$SECONDS
  echo "::group::map bake ($method)"
  if [ "$method" = project ]; then
    tools/map/bake.sh --timeout=$LIMIT 2>&1 | tee "$log"
  else
    MAP_BAKE_FLAGS="--display-driver x11 --rendering-driver vulkan --rendering-method $method --audio-driver Dummy --disable-vsync" \
      timeout -k 30 $((LIMIT + 60)) xvfb-run -a -s "-screen 0 1280x720x24" tools/map/bake.sh --timeout=$LIMIT 2>&1 | tee "$log"
  fi
  code=${PIPESTATUS[0]}
  echo "::endgroup::"
  renderer=$(grep -m1 -E ' - Using Device' "$log")
  echo "[map-ci] $method: exit $code, $(( SECONDS - t0 )) s, renderer: ${renderer:-none logged}"
  if [ "$method" != project ] && ! grep -qE '^Vulkan [0-9.]+ - (Forward\+|Mobile) - Using Device' "$log"; then
    echo "::warning::the $method map bake did not run on Vulkan (lavapipe)"
  elif check; then
    ok=$method
    [ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "map bake: $method, $(( SECONDS - t0 )) s, ${renderer:-renderer not logged}" >> "$GITHUB_STEP_SUMMARY"
    break
  fi
  # a bake that ran out of time would not be quicker on the Mobile renderer
  if [ "$code" = 124 ] || [ "$code" = 137 ] || grep -q '\[map-bake\] timed out' "$log"; then break; fi
done
if [ -z "$ok" ]; then
  echo "::error::no painted map: no bake finished on Vulkan with map.json and every tile it lists (logs: $LOGS/map-bake-*.log)"
  exit 1
fi
