# Benchmark de transcripción

Fecha: 2026-11-30 · Equipo: Apple M5, 16 GB, macOS 27.2 · Decisión resultante: [ADR 0004](decisiones/0004-motor-whisperkit.md)

## Qué se mide

- **Inferencia (ms)**: tiempo desde que el motor recibe el audio hasta que devuelve el texto, **con el modelo ya cargado**. Es lo que nota quien dicta, porque la app mantiene el modelo en memoria. Se excluye la carga del modelo. Mediana de 3 ejecuciones tras un calentamiento.
- **WER**: *word error rate*, porcentaje de palabras mal transcritas frente al texto de referencia (minúsculas, sin puntuación).

## Datos de prueba

Seis frases en [bench/phrases.tsv](../bench/phrases.tsv), generadas con las voces de macOS (`say`) y convertidas a WAV de 16 kHz mono:

| id | idioma | duración | contenido |
|---|---|---|---|
| es_corta | castellano | 5,4 s | Instrucción típica para Claude Code |
| es_tecnica | castellano | 6,2 s | Vocabulario técnico |
| es_mezcla | castellano + inglés | 4,3 s | "Haz un commit con el mensaje fix hotkey state machine…" |
| es_larga | castellano | 19,9 s | Explicación larga de una idea |
| ca_corta | catalán | 5,2 s | Frase cotidiana |
| en_tecnica | inglés | 6,7 s | Instrucción técnica |

**Limitación importante:** son voces sintéticas, limpias y sin ruido. Sirven para comparar motores entre sí, no para prometer una calidad absoluta. La app registra la latencia real de cada dictado en el historial; la cifra con voz real se publica en el README.

## Resultados

| Motor y modelo | Inferencia mediana | WER medio | Tamaño |
|---|---|---|---|
| whisper.cpp 1.9.6 · large-v3-turbo q5_0 · Metal | 1.005 ms | 4,2 % | 547 MB |
| whisper.cpp 1.9.6 · large-v3-turbo f16 · Metal | 1.045 ms | 4,4 % | 1,6 GB |
| **WhisperKit 1.1.1 · large-v3 turbo 632 MB · Neural Engine** | **618 ms** | **3,2 %** | **632 MB** |
| WhisperKit 1.1.1 · large-v3 turbo completo | 637 ms | 4,4 % | 1,6 GB |

Detalle del modelo elegido:

| frase | audio | inferencia | WER |
|---|---|---|---|
| es_corta | 5,4 s | 625 ms | 0 % |
| es_tecnica | 6,2 s | 653 ms | 0 % |
| es_mezcla | 4,3 s | 580 ms | 5,6 % |
| es_larga | 19,9 s | 1.311 ms | 4,3 % |
| ca_corta | 5,2 s | 611 ms | 0 % |
| en_tecnica | 6,7 s | 584 ms | 9,5 %* |

\* El "error" en inglés es que escribe "16 kHz" donde la referencia dice "sixteen kilohertz". Es correcto; la métrica WER no entiende de números.

## Hallazgos

1. **whisper.cpp tarda lo mismo con 4 s que con 20 s de audio** (~1 s). El encoder de Whisper siempre procesa ventanas de 30 s, así que hay un coste fijo.
2. **La detección automática de idioma duplica el encoder en whisper.cpp.** Desglose: con idioma automático, encoder = 877 ms; con idioma fijado, 435 ms.
3. **Fijar el idioma rompe el catalán.** Con `-l es`, la frase "Bon dia, avui vull acabar la primera versió…" sale como "Bon día, hoy voy a acabar la primera versión…": Whisper *traduce* en lugar de transcribir. Para alguien trilingüe, el idioma tiene que ser automático.
4. **Reducir el contexto de audio (`-ac`)** baja la latencia, pero empieza a meter errores ("Up Phone"). Descartado.
5. **WhisperKit hace el encoder en el Neural Engine en ~310 ms** y detecta el idioma en la misma pasada.
6. **El modelo grande no compensa.** La variante de 1,6 GB, que el README de WhisperKit recomienda para Mac, no mejoró ni velocidad ni calidad frente a la comprimida de 632 MB.
7. **Primer arranque de WhisperKit: ~2 min** (compilación del modelo para el Neural Engine; macOS la cachea). Los siguientes cargan en ~2,5 s.
8. Errores que comparten todos los motores: "Option" → "OpFone / Up Phone", "push a la rama" → "puja la rama". Son términos ingleses leídos por una voz española; un diccionario o prompt inicial podría corregirlos (trabajo futuro).

## Dictados largos: transcribir mientras se habla (2026-12-02)

Decisión resultante: [ADR 0012](decisiones/0012-transcripcion-mientras-se-habla.md).

**Qué se mide:** la espera desde que se suelta la tecla hasta tener el texto, y el WER frente al texto de referencia (sin mayúsculas ni signos). `Dictado --stream` reproduce cada audio como si llegara del micrófono, en bloques de 100 ms, a 4× la velocidad real salvo que se indique otra cosa. `Dictado --transcribe` es el método anterior: todo el audio al soltar la tecla.

**Datos:** dictados largos generados con las voces de macOS ([bench/long/](../bench/long/), [make_long_audio.sh](../bench/make_long_audio.sh)), con 2 s de silencio entre párrafos:

| Audio | Duración | Contenido |
|---|---|---|
| `mezcla_larga` | 48 s | 4 párrafos: castellano, catalán, inglés, castellano |
| `es_dictado_largo` | 1 min 49 s | 5 párrafos en castellano |
| `es_dictado_5min` | 5 min 31 s | El anterior tres veces (15 párrafos) |

**Resultados** (espera · WER · párrafos detectados):

| Audio | Al soltar (antes) | Mientras se habla, con contexto | **Mientras se habla, sin contexto (elegido)** |
|---|---|---|---|
| `mezcla_larga` | 1,9 s · 30,4 % · 1 | 1,1 s · 23,9 % · 4 | **0,7 s · 2,2 % · 4** |
| `es_dictado_largo` | 6,3 s · 2,0 % · 1 | 2,1 s · 2,0 % · 5 | **1,2 s · 2,0 % · 5** |
| `es_dictado_5min` | 16,5 s · 2,0 % · 1 | 2,0 s · 1,9 % · 15 | **1,2 s · 1,9 % · 15** |
| `es_dictado_5min`, en tiempo real (1×, como al dictar) | — | — | **1,5 s** · 15 trozos |

En tiempo real la espera sube algo (1,5 s frente a 1,2 s a 4×), probablemente porque el Neural Engine baja de ritmo entre trozo y trozo. Sigue siendo independiente de la duración: la cola nunca se queda atrás.

**Hallazgos**

1. **La espera ya no depende de la duración.** Al soltar solo queda el último trozo. En estas pruebas era un párrafo de ~20 s, y tardó ~1,2 s.
2. **El método anterior perdía un párrafo entero.** En `mezcla_larga`, el párrafo en inglés no aparecía en el resultado. De ahí el 30 % de WER.
3. **El contexto entre trozos traduce.** Pasar a Whisper el texto anterior hizo que el último párrafo, en castellano, saliera en inglés (el idioma del párrafo previo) y con frases inventadas. En castellano solo no mejoró nada y añadía ~0,9 s. Descartado.
4. **Cortes a mitad de frase.** Forzando trozos de 3–5 s (`--target 3 --short-pause 0.15`, 21 trozos en vez de 5), el WER sube de 2,0 % a 2,6 %. Whisper cierra cada trozo con punto y abre con mayúscula; el ensamblador lo repara ("con Apple. que" → "con Apple, que"). Lo que queda es algún error sin el contexto de la frase ("Llevad el" → "Lleva del").
5. **Limitación:** las voces sintéticas no hacen pausas de 0,45 s dentro de un párrafo, así que con los ajustes por defecto solo se cortó entre párrafos. Los umbrales hay que validarlos con dictados reales.

## Editor con IA: comparación de modelos (2026-12-02)

Decisión resultante: [ADR 0013](decisiones/0013-editor-de-texto-con-ia.md).

**Qué se mide:** cómo limpia y da formato cada modelo a una transcripción de Whisper, sin inventar.
- **Datos:** 30 casos inventados con su resultado esperado ([bench/editor/cases.jsonl](../bench/editor/cases.jsonl)): muletillas, correcciones, repeticiones, listas, cambios de tema, correo, prompt y chat, en castellano, catalán, inglés y mezcla, más casos trampa. Aparte, 3 dictados reales del autor que se quedan en local.
- **Cómo se ejecuta:** todos los modelos reciben las mismas instrucciones (`EditorPrompt`), en local y con temperatura 0.
- **Cómo se puntúa:** un único puntuador (`Dictado --edit-score`) mide el texto que la app pegaría. Si la edición pasa el `EditVerifier`, se pega. Si no, se repara con `EditRepair` (las palabras cambiadas vuelven a las dictadas y las añadidas se quitan). Si aun así no pasa, se pega lo dictado.

| Modelo (instrucciones) | Tamaño | Válidas a la primera | Reparadas | Borrados indebidos | Muletillas que dejó | Listas | Listas inventadas | Textos limpios intactos | Parecido | Latencia mediana |
|---|---|---|---|---|---|---|---|---|---|---|
| Apple Foundation Models (v1) | 0 (en el sistema) | 60 % | 12 | 7 casos | 20 de 55 | 3/6 | 4 | 4/6 | 91 % | 0,75 s |
| Apple Foundation Models (v2) | 0 (en el sistema) | 70 % | 9 | 6 casos | 17 de 55 | 4/6 | 2 | 3/6 | 92 % | 0,80 s |
| Qwen3-4B-Instruct 2507 (v1) | 2,3 GB | 80 % | 5 | 7 casos | 17 de 55 | 4/6 | 1 | 4/6 | 92 % | 0,90 s |
| Gemma 4 E2B (v1) | 3,6 GB | 90 % | 3 | 4 casos | 15 de 55 | 1/6 | 0 | 5/6 | 91 % | 0,40 s |
| Qwen3.5-2B (v2) | 1,8 GB | 90 % | 3 | 5 casos | 33 de 55 | 2/6 | 6 | 4/6 | 87 % | 0,42 s |
| **Qwen3.5-4B (v1)** | 3,1 GB | **93 %** | 2 | 4 casos | **11 de 55** | 4/6 | **0** | **5/6** | **95 %** | 0,94 s |
| **Qwen3.5-4B (v2)** | 3,1 GB | **93 %** | 2 | 5 casos | 15 de 55 | 4/6 | **0** | **5/6** | 94 % | 0,96 s |

Los modelos MLX, en un MacBook con M5 y 16 GB, en 4 bits. La v2 de las instrucciones añade: no usar sinónimos ni traducir términos, y hacer lista con tres elementos aunque la frase sea corta. Los informes por caso están en [bench/editor/results/](../bench/editor/results/).

**Hallazgos**

1. **El verificador es imprescindible.**
   - El modelo de Apple, ante una instrucción ya limpia, añadió una lista con frases nuevas ("Lee el archivo de configuración…").
   - Tradujo el catalán al castellano ("Ens veiem a les sis…" → "Vamos a las seis…"). El catalán no está entre sus idiomas.
   - Qwen3.5 cambió "o sea" por "es decir", "status" por "estado" y, en un dictado largo, inventó media frase.

   Sin verificación, todo eso se habría pegado.
2. **La reparación conserva el trabajo útil.** Ante una edición inválida, no hace falta tirarla entera: se restauran las palabras cambiadas y se quitan las añadidas. Con eso, el 100 % de los textos pegados contiene solo palabras dictadas, y se conservan los borrados de muletillas, las listas y la puntuación.
3. **Qwen3.5-4B es el mejor en casi todo:** el que más válidas da a la primera, el que más se parece a lo esperado, ninguna lista inventada y casi todos los textos limpios intactos. Su versión de 2B es el doble de rápida, pero se inventa listas y deja el doble de muletillas.
4. **Con dictados reales largos, todos los modelos son conservadores.** Qwen3.5-4B dejó 37 de 57 muletillas que yo habría quitado. El modelo de Apple dejó 50. Darles el texto en trozos de ~45 palabras, como hará la app, no lo cambió (35 de 57). Las listas y la puntuación sí mejoran mucho. Prefiero que el modelo peque de conservador antes que de borrar contenido.
5. **Latencia:** ~1 s por trozo corto en el modelo elegido. En la app se edita cada trozo mientras se habla (ADR 0012), así que al final solo espera el último.
6. **Limitación:** 30 casos son pocos para diferencias de uno o dos puntos. Sirven para descartar modelos claramente peores, no para afinar decimales.

## Cómo reproducirlo

```bash
brew install whisper-cpp whisperkit-cli ffmpeg
cd bench
./make_audio.sh
python3 bench.py whispercpp ~/Library/Application\ Support/Dictado/Models/ggml-large-v3-turbo-q5_0.bin
python3 bench.py whisperkit ~/Library/Application\ Support/Dictado/WhisperKit/models/argmaxinc/whisperkit-coreml/openai_whisper-large-v3-v20240930_turbo_632MB
```

Dictados largos (ADR 0012), con la app compilada:

```bash
./bench/make_long_audio.sh
APP=build/Dictado.app/Contents/MacOS/Dictado
$APP --transcribe bench/audio/{mezcla_larga,es_dictado_largo,es_dictado_5min}.wav > antes.txt
$APP --stream --speed 4 bench/audio/{mezcla_larga,es_dictado_largo,es_dictado_5min}.wav > ahora.txt
python3 bench/long_wer.py antes.txt
python3 bench/long_wer.py ahora.txt
```

Editor con IA (ADR 0013), con la app compilada:

```bash
APP=build/Dictado.app/Contents/MacOS/Dictado
$APP --edit-run apple bench/editor/cases.jsonl > apple.jsonl          # modelo de Apple
uv venv --python 3.12 bench/editor/.venv && uv pip install --python bench/editor/.venv/bin/python mlx-lm
bench/editor/.venv/bin/python bench/editor/run_mlx.py mlx-community/Qwen3.5-4B-4bit bench/editor/cases.jsonl > qwen.jsonl
$APP --edit-score bench/editor/cases.jsonl qwen.jsonl                  # informe en Markdown
```

Los resultados en bruto están en [bench/results/](../bench/results/).
