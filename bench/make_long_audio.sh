#!/usr/bin/env bash
# Synthesizes the long dictations in long/*.txt (one paragraph per line,
# "Voice|text") as 16 kHz mono WAV, with 2 s of silence between paragraphs,
# to test streamed transcription and paragraph breaks (ADR 0012).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p audio
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
ffmpeg -loglevel error -f lavfi -i anullsrc=r=16000:cl=mono -t 2 -c:a pcm_s16le "$tmp/pause.wav"
for txt in long/*.txt; do
  id="$(basename "$txt" .txt)"
  list="$tmp/$id.list"
  : > "$list"
  n=0
  while IFS='|' read -r voice text; do
    [[ -z "$text" ]] && continue
    n=$((n + 1))
    say -v "$voice" -o "$tmp/$id-$n.aiff" "$text"
    ffmpeg -loglevel error -y -i "$tmp/$id-$n.aiff" -ar 16000 -ac 1 -c:a pcm_s16le "$tmp/$id-$n.wav"
    [[ $n -gt 1 ]] && echo "file '$tmp/pause.wav'" >> "$list"
    echo "file '$tmp/$id-$n.wav'" >> "$list"
  done < "$txt"
  ffmpeg -loglevel error -y -f concat -safe 0 -i "$list" -c copy "audio/$id.wav"
  echo "audio/$id.wav ($(ffprobe -v error -show_entries format=duration -of csv=p=0 "audio/$id.wav") s)"
done

# ~5.5 min version for the long-dictation case: the Spanish dictation three times.
printf "file '%s'\nfile '%s'\nfile '%s'\nfile '%s'\nfile '%s'\n" \
  "$PWD/audio/es_dictado_largo.wav" "$tmp/pause.wav" "$PWD/audio/es_dictado_largo.wav" "$tmp/pause.wav" \
  "$PWD/audio/es_dictado_largo.wav" > "$tmp/x3.list"
ffmpeg -loglevel error -y -f concat -safe 0 -i "$tmp/x3.list" -c copy audio/es_dictado_5min.wav
echo "audio/es_dictado_5min.wav ($(ffprobe -v error -show_entries format=duration -of csv=p=0 audio/es_dictado_5min.wav) s)"
