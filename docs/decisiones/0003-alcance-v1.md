# 0003. Alcance de la v1: dictado e historial

- **Fecha**: 2026-11-30
- **Estado**: Aceptada para la v0.1; modificada en la v0.2 por la [ADR 0013](0013-editor-de-texto-con-ia.md). La versión base sigue usando un solo modelo (Whisper), pero la v0.2 añade un segundo modelo **opcional**, la limpieza con IA, que el usuario descarga y activa desde Ajustes. Antes se probó un modelo para formatear listas ([ADR 0008](0008-listas-con-modelo-de-apple.md)) y se descartó.
- **Proyecto**: Dictado por voz

## Contexto

El diseño inicial incluía modos según la app activa (prompt estructurado para Claude Code en VS Code, emails con tono propio en Gmail, texto natural en WhatsApp), limpieza del texto con un LLM local y un diccionario de términos técnicos.

Al plantear el desarrollo se decidió priorizar algo sencillo, que funcione bien y que se pueda terminar, documentar y enseñar en un vídeo.

## Opciones consideradas

1. **Alcance completo**: dictado, modos por app, LLM y diccionario. Más diferencial, pero cada modo añade latencia (el LLM local suma entre 0,5 y 2 s) y multiplica lo que hay que probar.
2. **Alcance mínimo**: dictado rápido, pegado en la app activa e historial local con fecha y hora.

## Decisión

Alcance mínimo (opción 2). La v1 incluye:

- Atajos: mantener Option derecho para hablar; Option derecho + Espacio para grabar en modo manos libres hasta volver a pulsar Option; Escape para cancelar.
- Transcripción local con Whisper.
- Pegado en la app activa (el texto queda también en el portapapeles).
- Historial local: texto, fecha y hora, app activa, duración del audio y latencia. Ventana para buscar y copiar, y opción de borrarlo.
- Píldora flotante que indica que se está grabando.

## Por qué

- Un producto pequeño y terminado se explica mejor que uno grande a medias.
- Sin LLM, la latencia depende solo de la transcripción, que es lo que se quiere medir y optimizar.
- El historial es útil en el día a día (recuperar un dictado que se pegó en el sitio equivocado) y no añade latencia.

## Consecuencias

- Se descartan para la v1, y quedan como trabajo futuro: modos según la app, limpieza con LLM, diccionario técnico y versión multiplataforma.
- El historial guarda texto dictado, que puede ser personal. Se guarda solo en local, nunca sale del equipo y se puede borrar.
- Whisper ya puntúa razonablemente bien; si la puntuación no basta, la primera mejora será el prompt inicial de Whisper, antes que un LLM.
