#!/usr/bin/env bash
# Rebuild the homepage movie from an off-screen take.
# Run client/tools/trailer/take.sh entry_sea_flight --keep-raw, then
# bash tools/entry-film.sh <directory containing frames.rgb and take.json>.
set -euo pipefail
take=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
node -e '
  const t = require(process.argv[1] + "/take.json");
  if (t.quality !== "ultra" || t.frames !== 636 || t.width !== 1920 ||
      t.height !== 1080 || t.fps !== 60 || t.bad_steps || t.time_slips)
    throw Error("Expected an uninterrupted ultra take at 1080p60");
' "$take"
test "$(wc -c < "$take/frames.rgb")" -eq $((1920 * 1080 * 3 * 636))
raw=(-f rawvideo -pixel_format rgb24 -video_size 1920x1080 -framerate 60)
enc=(-an -c:v libx264 -threads 4 -preset slow -profile:v high -pix_fmt yuv420p -colorspace bt709
     -color_primaries bt709 -color_trc bt709 -color_range tv -movflags +faststart)
# Overlap the last 36 frames with the first 36. The loop then runs from frame
# 35 straight into frame 36, with the broom and wake moving forward throughout.
ffmpeg -v error -y -filter_complex_threads 4 "${raw[@]}" -i "$take/frames.rgb" \
  "${raw[@]}" -t 0.6 -i "$take/frames.rgb" -filter_complex \
  "[0:v]trim=start_frame=36,setpts=PTS-STARTPTS,format=gbrp[body];
   [1:v]format=gbrp[lead];
   [body][lead]xfade=transition=fade:duration=0.6:offset=9.4,trim=end_frame=600,split[master][page];
   [master]scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=yuv420p[m];
   [page]select='not(mod(n,2))',setpts=N/30/TB,scale=1600:900:out_color_matrix=bt709:out_range=tv:flags=lanczos+accurate_rnd+full_chroma_int,format=yuv420p,
   eq=contrast=1.07:saturation=1.14:brightness=-0.006[v]" \
  -map '[m]' "${enc[@]}" -g 60 -crf 15 "$take/flight-1080p60.mp4" \
  -map '[v]' "${enc[@]}" -r 30 -g 60 -crf 19 -maxrate 4M -bufsize 6M "$take/sea-flight.mp4"
ffmpeg -v error -y -i "$take/sea-flight.mp4" -frames:v 1 -update 1 "$take/frame.png"
cwebp -quiet -q 92 -m 6 -sharp_yuv "$take/frame.png" -o "$take/sea.webp"
cp "$take/sea-flight.mp4" "$take/sea.webp" site/
