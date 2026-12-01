#!/usr/bin/env python3
"""Benchmark local Whisper engines on the phrases in phrases.tsv.

Measures inference latency (model load excluded, because the app keeps the
model in memory) and word error rate (WER) against the reference text.

Usage:
    python3 bench.py whispercpp <model.bin> [--runs N]
    python3 bench.py whisperkit <model_dir> [--runs N]
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import statistics
import subprocess
import sys
import time
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIO = HERE / "audio"
RESULTS = HERE / "results"


def load_phrases() -> list[dict]:
    with open(HERE / "phrases.tsv", encoding="utf-8") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def normalize(text: str) -> list[str]:
    text = unicodedata.normalize("NFC", text.lower())
    text = re.sub(r"[^\w\s']", " ", text)
    return text.split()


def wer(reference: str, hypothesis: str) -> float:
    ref, hyp = normalize(reference), normalize(hypothesis)
    prev = list(range(len(hyp) + 1))
    for i, r in enumerate(ref, 1):
        cur = [i] + [0] * len(hyp)
        for j, h in enumerate(hyp, 1):
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (r != h))
        prev = cur
    return prev[-1] / max(len(ref), 1)


def duration(wav: Path) -> float:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", str(wav)],
        capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def run_whispercpp(model: str, wav: Path) -> tuple[str, float]:
    """Return (text, inference_ms). Inference = total - load time."""
    out = subprocess.run(
        ["whisper-cli", "-m", model, "-f", str(wav), "-l", "auto", "-nt",
         "-t", "8"],
        capture_output=True, text=True, check=True)
    timings = dict(re.findall(r"(\w+) time =\s*([\d.]+) ms", out.stderr))
    text = " ".join(line.strip() for line in out.stdout.splitlines()).strip()
    return text, float(timings["total"]) - float(timings["load"])


def run_whisperkit(model_dir: str, wav: Path) -> tuple[str, float]:
    """WhisperKit CLI has no load/inference split, so we read its report."""
    report_dir = RESULTS / "wk_tmp"
    report_dir.mkdir(parents=True, exist_ok=True)
    start = time.perf_counter()
    out = subprocess.run(
        ["whisperkit-cli", "transcribe", "--model-path", model_dir,
         "--audio-path", str(wav), "--without-timestamps", "--report",
         "--report-path", str(report_dir)],
        capture_output=True, text=True, check=True)
    wall_ms = (time.perf_counter() - start) * 1000
    report = report_dir / f"{wav.stem}.json"
    data = json.loads(report.read_text()) if report.exists() else {}
    text = data.get("text") or out.stdout.strip()
    timings = data.get("timings", {})
    inference = timings.get("fullPipeline")
    if inference is None:
        return text, wall_ms
    return text, inference * 1000


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("engine", choices=["whispercpp", "whisperkit"])
    parser.add_argument("model")
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()

    runner = run_whispercpp if args.engine == "whispercpp" else run_whisperkit
    phrases = load_phrases()

    # Warm-up: the first run compiles GPU shaders / Neural Engine graphs.
    runner(args.model, AUDIO / f"{phrases[0]['id']}.wav")

    rows = []
    for p in phrases:
        wav = AUDIO / f"{p['id']}.wav"
        times, text = [], ""
        for _ in range(args.runs):
            text, ms = runner(args.model, wav)
            times.append(ms)
        rows.append({
            "id": p["id"], "lang": p["lang"],
            "audio_s": round(duration(wav), 1),
            "median_ms": round(statistics.median(times)),
            "wer": round(wer(p["text"], text), 3),
            "text": text,
        })

    RESULTS.mkdir(exist_ok=True)
    name = f"{args.engine}-{Path(args.model).stem}"
    (RESULTS / f"{name}.json").write_text(
        json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"\n## {name}\n")
    print("| frase | idioma | audio (s) | inferencia (ms) | WER |")
    print("|---|---|---|---|---|")
    for r in rows:
        print(f"| {r['id']} | {r['lang']} | {r['audio_s']} | "
              f"{r['median_ms']} | {r['wer']:.1%} |")
    print(f"\nWER medio: {statistics.mean(r['wer'] for r in rows):.1%} · "
          f"inferencia mediana: "
          f"{statistics.median(r['median_ms'] for r in rows)} ms")
    for r in rows:
        print(f"- {r['id']}: {r['text']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
