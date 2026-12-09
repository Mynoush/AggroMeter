#!/usr/bin/env bash
# Fails if a bundled alert sound is too quiet to hear in game (peak below -12 dBFS),
# or if it cannot be measured (ffmpeg missing or file not decodable).
cd "$(dirname "$0")/.." || exit 1
command -v ffmpeg >/dev/null 2>&1 || { echo "FAIL ffmpeg not found"; exit 1; }
fail=0
for f in Sounds/*.ogg; do
  peak=$(ffmpeg -hide_banner -i "$f" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \(-*[0-9.]*\) dB/\1/p')
  if ! [[ "$peak" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
    echo "FAIL $f could not be measured"; fail=1
  elif awk "BEGIN{exit !($peak < -12)}"; then
    echo "FAIL $f peak ${peak} dBFS"; fail=1
  else
    echo "PASS $f peak ${peak} dBFS"
  fi
done
exit $fail
