#!/usr/bin/env bash
# Synthesizes the benchmark phrases with macOS voices as 16 kHz mono WAV.
# Requires the voices Mónica (es_ES), Montse (ca_ES) and Samantha (en_US),
# installable from System Settings > Accessibility > Spoken Content.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p audio
tail -n +2 phrases.tsv | while IFS=$'\t' read -r id voice lang text; do
  say -v "$voice" -o "audio/$id.aiff" "$text"
  ffmpeg -loglevel error -y -i "audio/$id.aiff" -ar 16000 -ac 1 -c:a pcm_s16le "audio/$id.wav"
  rm "audio/$id.aiff"
  echo "audio/$id.wav"
done
