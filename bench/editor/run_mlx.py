#!/usr/bin/env python3
"""Runs the editor eval cases through a local MLX model (ADR 0013).

Uses exactly the instructions of the app (`Dictado --editor-prompt`) and
writes one JSON line per case, like `Dictado --edit-run apple`, so every
backend is scored by `Dictado --edit-score` with the same verifier.

    .venv/bin/python run_mlx.py mlx-community/Qwen3-4B-Instruct-2507-4bit cases.jsonl > out.jsonl

With --chunk-words N, long inputs are split at sentence ends into pieces of
about N words and edited one by one, as the app does with the segments of a
streamed dictation (ADR 0012).
"""
import json
import re
import subprocess
import sys
import time
from pathlib import Path

from mlx_lm import generate, load
from mlx_lm.sample_utils import make_sampler

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "build/Dictado.app/Contents/MacOS/Dictado"


def local_file(arg: str, suffix: str = ".jsonl") -> Path:
    """Only an existing file with this suffix inside the current directory."""
    base = Path.cwd().resolve()
    path = (base / arg).resolve()
    if not path.is_relative_to(base) or path.suffix != suffix or not path.is_file():
        sys.exit(f"Not a {suffix} file in this directory: {arg}")
    return path


def chunks(text: str, size: int) -> list[str]:
    sentences = re.split(r"(?<=[.?!…])\s+", text.strip())
    pieces, current = [], []
    for sentence in sentences:
        current.append(sentence)
        if sum(len(s.split()) for s in current) >= size:
            pieces.append(" ".join(current))
            current = []
    if current:
        pieces.append(" ".join(current))
    return pieces


def main(model_id: str, cases_path: str, chunk_words: int = 0) -> None:
    prompt = json.loads(subprocess.run([str(APP), "--editor-prompt"], capture_output=True, text=True,
                                       check=True).stdout)
    model, tokenizer = load(model_id)
    sampler = make_sampler(temp=0.0)

    def edit(text: str, style: str) -> str:
        messages = [
            {"role": "system", "content": prompt["instructions"]},
            {"role": "user", "content": prompt["user"][style].replace("{{TEXT}}", text)},
        ]
        # Thinking models (Qwen3.5) answer directly: no reasoning for an edit.
        chat = tokenizer.apply_chat_template(messages, add_generation_prompt=True, tokenize=False,
                                             enable_thinking=False)
        budget = int(len(tokenizer.encode(text)) * 1.6) + 64
        out = generate(model, tokenizer, prompt=chat, max_tokens=budget, sampler=sampler, verbose=False)
        return out.strip()

    edit("Hola.", "chat")  # warm-up
    for line in local_file(cases_path).read_text().splitlines():
        case = json.loads(line)
        start = time.perf_counter()
        result = {"id": case["id"], "output": "", "ms": 0}
        try:
            parts = chunks(case["input"], chunk_words) if chunk_words else [case["input"]]
            result["output"] = "\n\n".join(edit(part, case["style"]) for part in parts)
        except Exception as error:  # noqa: BLE001 - reported per case
            result["error"] = str(error)
        result["ms"] = int((time.perf_counter() - start) * 1000)
        print(json.dumps(result, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    size = 0
    if "--chunk-words" in args:
        i = args.index("--chunk-words")
        size = int(args[i + 1])
        del args[i:i + 2]
    if len(args) != 2:
        sys.exit("usage: run_mlx.py <model-id> <cases.jsonl> [--chunk-words N]")
    main(args[0], args[1], size)
