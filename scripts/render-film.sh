#!/usr/bin/env bash
# Renders the demo film from the app's real views (Dictado --render-film) and
# encodes the videos and the GIF used by the website and the README.
# No screen recording, no microphone: the result is the same on every run.
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/Dictado.app/Contents/MacOS/Dictado
[[ -x "$APP" ]] || ./scripts/build-app.sh
FRAMES="$(mktemp -d)"
trap 'rm -rf "$FRAMES"' EXIT

"$APP" --render-film "$FRAMES"

VIDEO=site/public/video
mkdir -p "$VIDEO" docs/portfolio/video docs/portfolio/img

# Full film (32 s): the dictations, the window, settings and about.
ffmpeg -loglevel error -y -framerate 30 -i "$FRAMES/f%04d.jpg" \
  -vf "scale=1600:-2:flags=lanczos" -c:v libx264 -crf 22 -preset slow -pix_fmt yuv420p -movflags +faststart \
  "$VIDEO/dictado-demo.mp4"
cp "$VIDEO/dictado-demo.mp4" docs/portfolio/video/demo.mp4

# Hero loop: the two dictations into the chat (0–15 s).
ffmpeg -loglevel error -y -framerate 30 -i "$FRAMES/f%04d.jpg" -t 15 \
  -vf "scale=1600:-2:flags=lanczos" -c:v libx264 -crf 23 -preset slow -pix_fmt yuv420p -movflags +faststart -an \
  "$VIDEO/dictado-hero.mp4"

# Posters: the list just pasted, and the history.
ffmpeg -loglevel error -y -i "$FRAMES/f0200.jpg" -vf "scale=1600:-2" -q:v 3 "$VIDEO/dictado-hero-poster.jpg"
ffmpeg -loglevel error -y -i "$FRAMES/f0560.jpg" -vf "scale=1600:-2" -q:v 3 "$VIDEO/dictado-demo-poster.jpg"

# README GIF: the first dictation (1–8 s), small.
ffmpeg -loglevel error -y -framerate 30 -start_number 30 -i "$FRAMES/f%04d.jpg" -t 7 \
  -vf "fps=12,scale=820:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  docs/portfolio/img/demo.gif

ls -la "$VIDEO" docs/portfolio/img/demo.gif docs/portfolio/video/demo.mp4
