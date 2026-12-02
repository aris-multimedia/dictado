#!/usr/bin/env python3
"""Shows the words an editor output added or changed, per case (debug aid)."""
import difflib
import json
import re
import sys
from pathlib import Path


def local_file(arg: str, suffix: str = ".jsonl") -> Path:
    """Only an existing file with this suffix inside the current directory."""
    base = Path.cwd().resolve()
    path = (base / arg).resolve()
    if not path.is_relative_to(base) or path.suffix != suffix or not path.is_file():
        sys.exit(f"Not a {suffix} file in this directory: {arg}")
    return path


def words(text):
    return re.findall(r"[\w']+", text.lower())


if len(sys.argv) != 3:
    sys.exit("usage: diff_words.py cases.jsonl results.jsonl")
cases = {json.loads(l)["id"]: json.loads(l) for l in local_file(sys.argv[1]).read_text().splitlines()}
for line in local_file(sys.argv[2]).read_text().splitlines():
    result = json.loads(line)
    a, b = words(cases[result["id"]]["input"]), words(result["output"])
    changes = [f"{' '.join(a[i1:i2]) or '∅'} → {' '.join(b[j1:j2])}"
               for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes()
               if op in ("replace", "insert")]
    if changes:
        print(f"{result['id']}: " + " | ".join(changes))
