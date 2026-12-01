# 0004. Motor de transcripción: WhisperKit con Whisper large-v3 turbo (632 MB)

- **Fecha**: 2026-11-30
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz
- **Sustituye a**: [0001](0001-transcripcion-local.md)

## Contexto

La transcripción es la parte que más pesa en la latencia. Objetivo: que el texto aparezca en torno a 1 s después de soltar la tecla, en local, gratis y con buena calidad en castellano, catalán, inglés y mezclas.

El ADR 0001 proponía whisper.cpp. Antes de escribir la app se midieron los candidatos en el Mac de desarrollo (Apple M5, 16 GB) con el mismo conjunto de frases. Metodología y resultados completos en [docs/benchmark.md](../benchmark.md).

## Opciones consideradas

| Opción | Inferencia mediana | WER medio | Tamaño | Notas |
|---|---|---|---|---|
| whisper.cpp, large-v3-turbo q5_0 (Metal) | 1.005 ms | 4,2 % | 547 MB | Detección de idioma = segunda pasada del encoder |
| whisper.cpp, large-v3-turbo f16 (Metal) | 1.045 ms | 4,4 % | 1,6 GB | Igual, más grande |
| whisper.cpp con idioma fijado | ~550 ms | — | 547 MB | **Traduce el catalán al castellano**: descartado |
| **WhisperKit, large-v3 turbo 632 MB (Neural Engine)** | **618 ms** | **3,2 %** | 632 MB | Detección de idioma sin coste extra |
| WhisperKit, large-v3 turbo completo | 637 ms | 4,4 % | 1,6 GB | El README de WhisperKit lo recomienda en Mac; no mejora |
| Parakeet (NVIDIA) | — | — | — | Sin catalán: descartado sin medir |
| Dictado nativo de Apple | — | — | — | Mal con mezcla de idiomas: descartado sin medir |

## Decisión

WhisperKit (paquete Swift de Argmax, licencia MIT) con el modelo `large-v3-v20240930_turbo_632MB`, detección automática de idioma y troceado por silencios (VAD) para dictados largos.

## Por qué

- **Un 40 % más rápido que whisper.cpp** en frases típicas (~620 ms frente a ~1.000 ms), con la misma calidad o mejor.
- **La detección de idioma es gratis.** whisper.cpp pasa el audio dos veces por el encoder cuando el idioma es automático; WhisperKit lo resuelve en la misma pasada.
- **Fijar el idioma no es una salida.** Con el idioma forzado a castellano, Whisper traduce las frases en catalán en vez de transcribirlas. Para alguien que mezcla idiomas, la detección automática es obligatoria.
- **Swift nativo.** Se añade como dependencia de Swift Package Manager, sin compilar C++ ni gestionar un XCFramework.
- **El modelo comprimido basta.** El de 1,6 GB no fue ni más rápido ni más preciso: se elige el de 632 MB, que además descarga en un tercio del tiempo. Medir contradijo la recomendación del fabricante.

## Consecuencias

- **Primer arranque lento.** Core ML compila el modelo para el Neural Engine la primera vez (≈2 min en un M5). La app lo indica ("Preparando el modelo, solo la primera vez"); los arranques siguientes cargan en unos 2–3 s.
- **Requiere macOS 14+ y Apple Silicon** para el rendimiento medido. En Macs Intel funcionaría mucho más lento (no se soporta oficialmente).
- **La latencia crece con la duración.** Un dictado de 20 s tarda ~1,3 s. La mejora natural es transcribir por trozos mientras se habla (pendiente).
- **Los audios del benchmark son sintéticos** (voces de macOS). Hay que repetirlo con voz real y ruido ambiente; la app ya registra la latencia real de cada dictado en el historial.
- El modelo se descarga de Hugging Face (`argmaxinc/whisperkit-coreml`) la primera vez; después funciona sin internet.
