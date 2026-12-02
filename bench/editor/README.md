# Batería de pruebas del editor con IA

Compara modelos para el editor que limpia y da formato a los dictados ([ADR 0013](../../docs/decisiones/0013-editor-de-texto-con-ia.md)). Resultados en [docs/benchmark.md](../../docs/benchmark.md#editor-con-ia-comparación-de-modelos-2026-12-02).

| Archivo | Qué es |
|---|---|
| `cases.jsonl` | 30 casos inventados: transcripción de Whisper y resultado esperado (generados con `make_cases.py`) |
| `run_mlx.py` | Ejecuta los casos con un modelo de MLX, con las mismas instrucciones que la app |
| `diff_words.py` | Muestra las palabras que un modelo cambió o añadió (para depurar) |
| `results/` | Salidas de cada modelo (`.jsonl`) e informes puntuados (`.md`). Sufijo `-v1`: primera versión de las instrucciones |
| `private/` | Dictados reales del autor. **No se sube a Git** |

```bash
# Desde la raíz del repositorio, con la app compilada (./scripts/build-app.sh)
APP=build/Dictado.app/Contents/MacOS/Dictado
$APP --edit-run apple bench/editor/cases.jsonl > apple.jsonl      # modelo de Apple
$APP --edit-run mlx   bench/editor/cases.jsonl > qwen.jsonl       # Qwen3.5 4B, como en la app

uv venv --python 3.12 bench/editor/.venv
uv pip install --python bench/editor/.venv/bin/python mlx-lm
bench/editor/.venv/bin/python bench/editor/run_mlx.py mlx-community/Qwen3.5-4B-4bit bench/editor/cases.jsonl > otro.jsonl

$APP --edit-score bench/editor/cases.jsonl qwen.jsonl            # informe en Markdown
```

Cómo se puntúa: el texto que la app pegaría (la edición si pasa `EditVerifier`, si no su reparación con `EditRepair`, si no lo dictado) frente al resultado esperado. Se miden los borrados indebidos, las muletillas que quedan, las listas, los párrafos, los textos que no había que tocar, el parecido y la latencia.
