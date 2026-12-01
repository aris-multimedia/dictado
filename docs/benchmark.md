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

## Cómo reproducirlo

```bash
brew install whisper-cpp whisperkit-cli ffmpeg
cd bench
./make_audio.sh
python3 bench.py whispercpp ~/Library/Application\ Support/Dictado/Models/ggml-large-v3-turbo-q5_0.bin
python3 bench.py whisperkit ~/Library/Application\ Support/Dictado/WhisperKit/models/argmaxinc/whisperkit-coreml/openai_whisper-large-v3-v20240930_turbo_632MB
```

Los resultados en bruto están en [bench/results/](../bench/results/).
