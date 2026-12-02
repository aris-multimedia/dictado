#!/usr/bin/env python3
"""WER and paragraph count for the long dictations (ADR 0012).

Reads the output of `Dictado --transcribe` (one line per file) or
`Dictado --stream` ("### file ..." headers followed by the text) and compares
it with the references in long/*.txt. Case and punctuation are ignored.

    python3 long_wer.py results.txt
"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).parent


def words(text):
    return re.sub(r"[^\w\s']", " ", text.lower()).split()


def wer(ref, hyp):
    r, h = words(ref), words(hyp)
    row = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, row[0] = row[0], i
        for j in range(1, len(h) + 1):
            prev, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
    return row[len(h)] / max(len(r), 1)


def references():
    refs = {}
    for txt in sorted((HERE / "long").glob("*.txt")):
        paras = [line.split("|", 1)[1].strip() for line in txt.read_text().splitlines() if "|" in line]
        refs[f"{txt.stem}.wav"] = paras
    if "es_dictado_largo.wav" in refs:
        refs["es_dictado_5min.wav"] = refs["es_dictado_largo.wav"] * 3
    return refs


def results_file(arg):
    """Only an existing .txt results file inside the current directory."""
    base = Path.cwd().resolve()
    path = (base / arg).resolve()
    if not path.is_relative_to(base) or path.suffix != ".txt" or not path.is_file():
        sys.exit(f"Not a results .txt file in this directory: {arg}")
    return path


def outputs(path):
    out, current = {}, None
    for line in path.read_text().splitlines():
        if line.startswith("### "):
            current = line[4:].split("\t")[0]
            out[current] = ""
        elif current:
            out[current] += line + "\n"
        else:
            parts = line.split("\t")
            if len(parts) >= 4:
                out[parts[0]] = parts[3]
    return out


if __name__ == "__main__":
    refs = references()
    if len(sys.argv) != 2:
        sys.exit("usage: long_wer.py results.txt")
    for name, text in outputs(results_file(sys.argv[1])).items():
        if name not in refs:
            continue
        paragraphs = len([p for p in text.strip().split("\n\n") if p.strip()])
        print(f"{name}\tWER {wer(' '.join(refs[name]), text) * 100:.1f} %\tpárrafos {paragraphs}/{len(refs[name])}")
