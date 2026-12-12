#!/bin/bash
# Bake the painted map (assets/map/, gitignored) from the baked world (assets/world/). Run it after every world bake:
#   tools/map/bake.sh                          all levels (2048 / 4096 / 8192 px): about 25 s, 81 files, 28 MB
#   tools/map/bake.sh --levels=2048 --preview=.tmp/map.jpg      the overview only, plus a jpg to look at
#   tools/map/bake.sh --crop=-2160,-600,600,1200 --out=.tmp/city.png   one area (centre x, z, size m, px)
# Off-screen like tools/shot.sh: the 1x1 window is parked off the screen, the bake renders into its own viewports.
# On Linux (CI: tools/ci/map-bake.sh) the run sits in a virtual X screen (xvfb-run), so the window is not parked, and
# MAP_BAKE_FLAGS carries engine flags for the drawing run (display, rendering driver and method, audio).
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-tools/godot.sh}"
read -r -a FLAGS <<< "${MAP_BAKE_FLAGS:-}"
# shellcheck disable=SC2054
WIN=(--resolution 1x1 --position -30000,-30000)
[ "$(uname -s)" = Linux ] && WIN=()
"$GODOT" --headless --path . --import >/dev/null 2>&1   # the world's chunk GLBs, imported
exec "$GODOT" ${FLAGS[@]+"${FLAGS[@]}"} --path . ${WIN[@]+"${WIN[@]}"} -s res://tools/map/bake.gd -- --offscreen "$@"
