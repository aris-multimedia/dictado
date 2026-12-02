# 0012. Transcribir mientras se habla y separar en párrafos por las pausas

- **Fecha**: 2026-12-02
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

Con la app en uso diario, el autor dicta a menudo mensajes de 4 o 5 minutos. El historial real mostraba que la espera crecía con la duración:

| Duración del audio | Dictados | Espera media | Espera máxima |
|---|---|---|---|
| menos de 15 s | 4 | 0,7 s | 0,8 s |
| 30–60 s | 4 | 2,1 s | 2,4 s |
| 1–2 min | 10 | 4,2 s | 5,7 s |
| más de 4 min | 2 | 11,2 s | 12,5 s |

**La causa:** la app ya troceaba el audio por las pausas (`chunkingStrategy: .vad`) y WhisperKit procesaba varios trozos a la vez, pero todo empezaba al soltar la tecla. Mientras el usuario hablaba, el modelo estaba parado.

**El segundo problema:** un dictado de 5 minutos llegaba como un único bloque de texto, sin párrafos.

## Opciones consideradas

1. **Dejarlo como estaba.** Es sencillo, pero la espera crece unos 2,5 s por cada minuto hablado.
2. **`AudioStreamTranscriber` de WhisperKit.** Vuelve a transcribir sin parar los últimos segundos de audio y va confirmando segmentos. Está pensado para subtítulos en directo, donde hay que ver el texto mientras se habla. Gasta más Neural Engine y batería, y es más difícil de controlar.
3. **Un segmentador propio y una cola.**
   - Un detector de pausas por energía corta el audio en trozos mientras se graba.
   - Cada trozo terminado se transcribe en segundo plano, en orden.
   - Al soltar, solo queda el último.

## Decisión

Opción 3, con estas piezas:

- **`SpeechSegmenter` (DictadoCore, lógica pura con tests).** Analiza el audio en bloques de 30 ms y corta en estos casos:
  - **Pausa larga (≥ 1,2 s)** si ya hay al menos 1 s de voz. Son las candidatas a párrafo.
  - **Pausa corta (≥ 0,45 s)** cuando el trozo ya lleva 12 s de voz. Trozos largos significan menos pasadas del modelo.
  - **Nunca más de 28 s.** Whisper lee ventanas de 30 s, así que se corta en el bloque más silencioso de los últimos 4 s.

  **Los trozos son contiguos:** cada uno empieza donde acabó el anterior. Así nunca se pierde audio, aunque una sílaba suave se confunda con silencio. Solo se recorta un silencio de más de 10 s, del que se conservan los últimos 2 s.

  **Umbral de silencio adaptativo:** tres veces el ruido de fondo, con un mínimo fijo y un techo. Baja rápido con el silencio y sube muy despacio, así que una voz continua nunca se toma por ruido.
- **`DictationStream` (app).**
  - Recibe el audio del micrófono en orden, a través de un `AsyncStream`.
  - Transcribe cada trozo en cuanto se cierra, uno detrás de otro.
  - Al terminar, espera solo a la cola.
- **`TranscriptAssembler` (DictadoCore).** Une los trozos:
  - **Salto de párrafo** si hay una pausa larga y el trozo anterior acaba en punto. Una pausa para pensar a mitad de frase se une con un espacio.
  - **Reparación de las marcas de un corte a mitad de frase.** Whisper cree que cada trozo es un texto completo, así que deja un punto donde iba una coma ("con Apple. que" → "con Apple, que") o una mayúscula tras una coma en palabras como "a", "porque" o "and" ("Barcelona, A las 10" → "Barcelona, a las 10"). Los nombres propios no se tocan.
- **Sin contexto entre trozos.** Cada trozo se transcribe por separado y detecta su propio idioma.
- **Ajustes ▸ Separar en párrafos**, activado por defecto.

## Por qué

Medido con `Dictado --stream` (reproduce un audio como si llegara del micrófono) y con voces sintéticas largas (`bench/make_long_audio.sh`). El detalle está en [docs/benchmark.md](../benchmark.md#dictados-largos-transcribir-mientras-se-habla-2026-12-02).

| Audio | Al soltar (antes) | Mientras se habla, con contexto | **Mientras se habla, sin contexto** |
|---|---|---|---|
| 48 s, tres idiomas | 1,9 s · WER 30,4 % | 1,1 s · WER 23,9 % | **0,7 s · WER 2,2 %** |
| 1 min 49 s, castellano | 6,3 s · WER 2,0 % | 2,1 s · WER 2,0 % | **1,2 s · WER 2,0 %** |
| 5 min 31 s, castellano | 16,5 s · WER 2,0 % | 2,0 s · WER 1,9 % | **1,2 s · WER 1,9 %** |

- **La espera deja de depender de la duración.** Un dictado de 5 minutos tarda lo mismo que uno de 1 minuto: lo que dura transcribir el último trozo. Reproduciendo el audio de 5 min 31 s en tiempo real, como al dictar, la espera fue de 1,5 s.
- **El método anterior perdía texto.** En el dictado de tres idiomas, el párrafo en inglés desaparecía entero del resultado, sin ningún aviso. Con un trozo por párrafo no se pierde nada.
- **El contexto entre trozos se probó y se descartó.**
  - **La idea:** pasar a Whisper el texto anterior (`promptTokens`) para conservar la puntuación y los nombres.
  - **El resultado:** cuando el idioma cambia, Whisper sigue en el idioma del contexto. El último párrafo, en castellano, salió traducido al inglés y con frases inventadas.
  - **En un solo idioma:** no mejoró nada medible y añadía casi 1 s, porque el decodificador procesa el texto previo palabra a palabra.
  - El código se queda, desactivado (`--context` en la autocomprobación), para repetir la prueba si cambia el modelo.
- **Los párrafos salen bien:** 5 de 5, 4 de 4 y 15 de 15 en las pruebas.
- **Forzando cortes a mitad de frase** (trozos de 3–5 s, 21 en vez de 5), el WER pasa de 2,0 % a 2,6 %. Las marcas de puntuación del corte se reparan. Lo que queda es algún error de Whisper sin el contexto de la frase entera ("Llevad el" → "Lleva del"). Con los ajustes por defecto esos cortes son raros: solo tras 12 s seguidos de voz.

## Revisión tras la primera prueba real (2026-12-02)

En el primer dictado real con la versión nueva (1 min 25 s), la espera fue de 0,09 s: al soltar la tecla, el último trozo ya estaba transcrito. Antes, un dictado de 4 minutos esperaba 11,7 s.

La misma prueba mostró un párrafo de más. El autor hizo una pausa para pensar justo después de un punto y siguió la misma frase, y Whisper empezó el trozo siguiente en minúscula. **Regla añadida:** un trozo que empieza en minúscula continúa la frase, así que nunca abre párrafo y el punto anterior pasa a coma. La regla está cubierta por un test.

## Revisión: hablar deprisa y sin pausas (2026-12-02)

Un dictado real de 43 s, leído de corrido, esperó 5,7 s. Casi no hubo pausas de 0,45 s, así que los trozos llegaban al límite de 28 s, y al soltar quedaba mucho audio por transcribir y editar. La idea del autor fue cortar cada cierto tiempo aunque no haya pausa, y dejar que el sistema decida si el corte cayó a mitad de frase.

**Cambio:**
- **Desde los 12 s de voz basta un respiro de 0,2 s** para cortar.
- **El límite duro baja de 28 s a 16 s**, y se corta en el bloque más silencioso de los últimos 4 s.
- **La continuidad la resuelven las piezas que ya existían:** el ensamblador repara las marcas del corte y `EditUnits` (ADR 0013) edita juntos los trozos de una misma frase.

| Voz sintética, ~20 s sin pausas por párrafo | Antes | Ahora |
|---|---|---|
| Último trozo al soltar | 19,7 s | 6,9 s |
| Espera, 1 min 49 s y 5 min 31 s | 1,2 s | 0,66 s |
| WER | 2,0 % | 2,6 % |

Se acepta perder 0,6 puntos de precisión a cambio de la mitad de espera. Con el editor activado, las marcas de los cortes se corrigen.

## Revisión: las pausas no son párrafos (2026-12-02)

En el uso real, una pausa al acabar una frase era a menudo alguien pensando, no un cambio de tema. **Sin editor**, una pausa abre párrafo solo si dura 2 s (antes 1,2 s) y el párrafo anterior tiene al menos 25 palabras. **Con el editor**, los párrafos los decide la pasada de estructura, que lee el texto entero (ADR 0013).

## Consecuencias

- **Los saltos de línea se pegan en la app de destino.** Los editores, el correo, los chats y Claude Code los aceptan. Un campo de una sola línea los convierte en espacios. Por eso se pueden desactivar en Ajustes.
- **El Neural Engine trabaja mientras se habla.** Es poco: unos 0,6 s por cada trozo de 12–20 s.
- **Las voces sintéticas apenas hacen pausas dentro de un párrafo**, así que los umbrales (0,45 s, 1,2 s y 12 s) hay que validarlos con dictados reales. La app guarda en el historial la latencia de cada dictado, y el registro del sistema anota cuántos trozos tuvo y cuánto duró el último.
- **Un ruido de fondo constante** por encima del techo del umbral (por ejemplo, un ventilador muy fuerte) impide detectar pausas. Entonces solo se corta cada 28 s y no hay párrafos. La transcripción no se pierde.
- **Base para el editor con IA ([ADR 0013](0013-editor-de-texto-con-ia.md)).** El editor también trabajará trozo a trozo mientras se habla. Sin este paso, editar un texto de 5 minutos al final añadiría segundos de espera.
