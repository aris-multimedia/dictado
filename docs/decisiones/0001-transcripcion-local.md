# 0001. Transcripción en local con whisper.cpp

- **Fecha**: 2026-11-30
- **Estado**: Sustituida por [0004](0004-motor-whisperkit.md)
- **Proyecto**: Dictado por voz

## Contexto
Hace falta una transcripción rápida, gratuita y de buena calidad en castellano, catalán e inglés.

## Opciones consideradas
1. **whisper.cpp local con large-v3-turbo** (Metal en Apple Silicon): privado, gratis y sin internet. Depende del hardware.
2. **Groq API con whisper-large-v3-turbo**: muy rápido y gratis con límites, pero el audio sale del equipo.
3. **Dictado nativo de macOS**: gratis, pero con peor calidad y sin control.

## Decisión
Propuesta: opción 1 como principal y opción 2 como alternativa configurable.

## Por qué
- Coste cero y privacidad (se dicta código y textos personales).
- Con el modelo cargado en memoria, la latencia debería ser competitiva. Hay que medirlo.

## Consecuencias
- Si el Mac no es Apple Silicon, la opción 2 pasa a ser la principal.
- Medir la latencia desde el primer prototipo.

## Actualización (2026-11-30)
- El hardware se confirmó: Apple M5 con 16 GB, así que la transcripción local es viable y Groq no hace falta.
- La idea de transcribir en local se mantiene, pero el motor cambia: el benchmark mostró que WhisperKit (Core ML, Neural Engine) es más rápido que whisper.cpp. Ver [0004](0004-motor-whisperkit.md) y [benchmark](../benchmark.md).
