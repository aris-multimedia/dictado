# 0013. Editor de texto con IA: limpiar y dar formato sin inventar

- **Fecha**: 2026-12-02
- **Estado**: Aceptada e implementada en la v0.2 (2026-12-02). El modelo elegido, los resultados y los cambios respecto al diseño están en [Implementación](#implementación-2026-12-02).
- **Proyecto**: Dictado por voz

## Contexto

Whisper transcribe con buena puntuación, pero escribe todo lo que se dice, tal cual:

- **Muletillas y coletillas** ("o sea", "¿vale?", "¿sabes?") y palabrotas usadas como énfasis.
- **Correcciones sobre la marcha** ("el martes, ah no, perdona, el miércoles"): llegan las dos versiones.
- **Arranques en falso y repeticiones** ("para que… para que").
- **Ni listas, ni estructura**, y un dictado largo llega como un bloque (los párrafos los resuelve la ADR 0012).

El autor usa Wispr Flow como referencia. Lo que más valora de esa herramienta, además de la velocidad, es justo esa capa: quita muletillas y correcciones, pone guiones, estructura y saltos de línea, y deja una puntuación que parece revisada por una persona. Lo quiere tanto para prompts dirigidos a agentes de IA como para correos.

**Restricción principal:** el texto final no puede contener frases que no se hayan dicho. La ADR 0008 ya demostró el riesgo: pidiendo al modelo de Apple que diera formato libremente, añadió frases a una instrucción.

## Opciones consideradas

**Qué tipo de modelo**
1. **"Usar Whisper dos veces".** No es posible: Whisper solo entiende audio, no corrige texto. Hace falta un modelo de lenguaje.
2. **Un modelo de restauración de puntuación** (tipo BERT). No puede inventar palabras, pero solo pone comas y puntos, que Whisper ya hace. No quita muletillas ni da estructura. Descartado.
3. **Modelo de lenguaje en la nube.** Es el de más calidad, pero el texto sale del Mac, y eso contradice el producto. Descartado.
4. **Modelo de lenguaje local.** Hay dos candidatos:
   - el **modelo de Apple** (Foundation Models): ya está en el Mac, no añade descarga y ~1 s medido en la ADR 0008;
   - un **modelo pequeño con MLX** (Qwen, Gemma o similar, de 3–4 B y ~2 GB): corre en la GPU mientras Whisper usa el Neural Engine, así que trabajan a la vez.

**Cómo impedir que invente**
1. **Pedirle que reescriba el texto y confiar en las instrucciones.** Falló en la ADR 0008. Descartado.
2. **Regla estricta:** solo puede borrar palabras y añadir formato. Es verificable en código, pero deja errores sin arreglar: la gramática irregular de una lista ("leer / limpia / genera") y las palabras o nombres que Whisper oye mal ("Jhonatan" por "Jonathan").
3. **Regla estricta con dos excepciones verificables.** Elegida por el autor.

## Decisión

**Qué puede hacer el editor**
- **Borrar:** muletillas, coletillas, arranques en falso, repeticiones y correcciones sobre la marcha. Se conserva solo la versión corregida.
- **Borrar palabrotas y expresiones de relleno**, salvo que el contexto las haga imprescindibles para el sentido. Para un lector que es una IA no aportan nada.
- **Dar formato:** puntuación, mayúsculas, párrafos, listas con guiones y saltos de línea.
- **Excepción 1, terminaciones:** cambiar la terminación de una palabra que ya está en el texto (misma raíz; "quita" → "quitar") para que la gramática concuerde.
- **Excepción 2, palabras clave:** cambiar una palabra por otra de la lista de palabras clave del usuario si suenan parecido ("Whisper Flow" → "Wispr Flow"). La lista llegará con la función de palabras clave.

**Qué no puede hacer:** añadir palabras nuevas, reordenar el contenido ni resumir.

**Cómo se garantiza, en tres capas**
1. **Por diseño.** El modelo no devuelve texto libre. Devuelve operaciones sobre las palabras dictadas: quitar la palabra *n*, salto antes de la palabra *m*, lista entre *a* y *b*, cambiar la terminación de *k*. La app compone el texto final con las palabras originales.
2. **Verificación en código antes de pegar.**
   - Cada palabra del resultado tiene que salir del dictado, en el mismo orden, o ser una excepción permitida y comprobada (misma raíz, o una palabra clave parecida).
   - Si no cuadra, si se ha borrado más de un ~30 % o si tarda demasiado, se pega el texto de Whisper sin editar.
3. **Red de seguridad.** El historial guarda el texto original y el editado, y se puede copiar cualquiera de los dos.

**Cuándo trabaja**
- **Trozo a trozo, mientras se habla**, siguiendo la cola de la ADR 0012: Whisper transcribe el trozo siguiente mientras el editor pule el anterior. Al final solo se edita el último trozo.
- **Pistas acústicas:** la duración de las pausas, que ya se mide, se pasa al editor. Una pausa larga sugiere párrafo; una corta antes de "no, perdona" sugiere corrección.
- **Estilo según la app de destino**, que ya se detecta: prompt (terminal, editores, Claude Code), correo (saludo y despedida aparte) o chat (limpieza ligera). Siempre sin añadir palabras.

**Cómo se elige el modelo**
- **Una batería de ~30 dictados con su resultado esperado**, montada antes de programar el editor. Incluye casos difíciles: una corrección *citada* ("cuando digo «ah, no, perdona»…") no se borra; los nombres propios no se tocan.
- **Métricas:** muletillas y correcciones quitadas bien, borrados indebidos (deberían ser 0), validez de la verificación, latencia y memoria.
- **Se compara el modelo de Apple con uno de MLX y gana el que tenga mejores datos.** Si los dos juzgan mal qué sobra, el plan B es un ajuste fino (LoRA con MLX, gratis y en local).
- **Privacidad:** los dictados reales del historial se quedan en local. Al repositorio solo se suben ejemplos inventados.

## Por qué

- **Que no pueda inventar, en lugar de esperar que no lo haga.** La estructura de la respuesta y la verificación hacen la garantía comprobable, sin depender de lo bien que se porte el modelo.
- **Las dos excepciones cubren lo que la regla estricta dejaba mal**, y ambas se pueden verificar en código.
- **Coste:** 0 €. El modelo de Apple no añade descarga. El de MLX, si gana, añade ~2 GB la primera vez.

## Consecuencias

- **Primero, la batería de pruebas.** Sin ella no hay forma de saber si el editor mejora o estropea los dictados.
- **Requisitos:** el modelo de Apple necesita macOS 26 con Apple Intelligence activado. Si no está disponible, la app pega el texto de Whisper.
- **Latencia:** la edición de cada trozo se suma al final solo para el último. Objetivo: menos de 2 s en total para un dictado de 5 minutos.
- **Lo que queda fuera:** detectar la entonación del audio (preguntas o énfasis por la voz). Se podría estudiar más adelante.

## Implementación (2026-12-02)

### Modelo elegido: Qwen3.5-4B (4 bits) con MLX

Comparación completa en [docs/benchmark.md](../benchmark.md#editor-con-ia-comparación-de-modelos-2026-12-02). Resumen con las instrucciones definitivas:

| | Modelo de Apple | **Qwen3.5-4B** |
|---|---|---|
| Ediciones válidas a la primera | 70 % | **93 %** |
| Listas inventadas | 2 | **0** |
| Textos limpios intactos | 3/6 | **5/6** |
| Parecido con lo esperado | 92 % | **94 %** |
| Catalán | lo traduce al castellano (no lo soporta) | lo respeta |
| Descarga | 0 | 3 GB |

**Descartados:**
- **Qwen3-4B:** peor en todo.
- **Gemma 4 E2B:** muy rápido (0,4 s), pero solo acertó 1 de 6 listas.
- **Qwen3.5-2B:** el doble de rápido, pero se inventa listas y deja el doble de muletillas.

El usuario eligió Qwen3.5-4B sabiendo los costes: 3 GB de descarga, memoria mientras está cargado y compilación más pesada.

### Cambios respecto al diseño

- **Las operaciones por posición, sustituidas por texto libre con verificación y reparación.** El diseño pedía que el modelo devolviera operaciones ("quitar la palabra *n*"), pero los modelos pequeños cuentan mal las posiciones. Ahora devuelven texto, y la garantía la da el código:
  - **`EditVerifier`:** comprueba que el texto solo contiene palabras dictadas, en orden, salvo las dos excepciones de terminaciones y palabras clave.
  - **`EditRepair` (nuevo):** si la edición cambia o añade palabras, se restauran las dictadas en su sitio y se quitan las añadidas. Los borrados válidos y el formato se conservan.
  - **`EditGuard`:** usa la edición si es válida, si no su reparación, y si no lo dictado.

  Así, el 100 % de lo que se pega contiene solo palabras dictadas, sin tirar el trabajo útil del modelo.
- **Los párrafos los siguen poniendo las pausas.** El modelo partía cada frase en un párrafo. Como edita trozo a trozo, en la app se le quitan los saltos de párrafo y se le dejan las listas (`TranscriptAssembler.keepOnlyListBreaks`). Excepción: en el correo se respeta su formato, con el saludo y la despedida en su línea.
- **Los textos de menos de 6 palabras no se editan.** "Vale" o "Gracias" no necesitan editor, y así no pagan ~1 s más.
- **Sin red tras la descarga.** Si el modelo ya está en `~/Library/Application Support/Dictado/LLM`, se carga del disco sin conectarse a Hugging Face. Se descubrió porque la biblioteca intentaba volver a descargar archivos.
- **Memoria.** El modelo se empieza a cargar al empezar a dictar, mientras se habla, y se libera tras 5 minutos sin uso. Medido con `/usr/bin/time -l`: el proceso con el editor cargado llega a un pico de 3,6 GB, frente a 0,2 GB solo con Whisper.
- **La descarga es explícita**, con un botón en Ajustes ("Descargar (3 GB)"). Mientras no esté, se pega lo transcrito.
- **El historial guarda el texto original** junto al editado (`original_text`). Con clic derecho se puede copiar "lo que dije, sin editar".

### Resultados de extremo a extremo

Medido con `Dictado --stream --edit`, con voz sintética en tiempo real:

| Audio | Sin editor | Con editor | Ediciones |
|---|---|---|---|
| 24 s con muletillas, una corrección y una lista | 0,7 s | 1,9 s | 3 de 3 válidas |
| 48 s en tres idiomas | 0,7 s | 2,1 s | 4 de 4 válidas; el catalán y el inglés se mantienen |

Resultado del primer audio: desaparecen "Vale pues, o sea… ¿vale?", "el martes, ah no, perdona, el miércoles" queda como "el miércoles", y la compra sale como lista con guiones.

### Primera prueba real (2026-12-02)

Un dictado del autor de 65 s, con voz real, apareció 0,04 s después de soltar la tecla: el editor ya había terminado mientras hablaba. Quitó varias muletillas y frases de relleno, y mejoró la puntuación.

**Falló la lista.** El autor hizo una pausa larga a mitad de una lista de la compra, después de nombrar dos productos, y luego nombró tres más. La pausa partió el dictado en dos trozos, y el editor, al verlos por separado, no reconoció la lista. Además, los puntos suspensivos se tomaban como final de frase y se metía un párrafo en medio.

**Cambios:**
- **`EditUnits`:** el editor trabaja por frases completas. Un trozo que no acaba en punto, interrogación o exclamación (sino en "…", coma, dos puntos o nada) espera al siguiente, y se editan juntos, con un máximo de 150 palabras.
- **Los puntos suspensivos indican que la frase sigue:** nunca abren párrafo.

Con la frase real unida, el editor devuelve la lista de cinco elementos con guiones y quita las muletillas, con un 98 % de parecido con lo esperado. El caso se añadió a la batería privada.

**Limitación conocida:** si Whisper cierra el trozo con un punto a mitad de la lista (pasó con la voz sintética, no con la real), las dos mitades se editan por separado.

### Segunda prueba real: el editor sabía hacer la lista (2026-12-02)

El autor dictó una lista de la compra de cinco productos dentro de una explicación larga, y no salió la lista. Además, echaba de menos el formato que da Wispr Flow a las explicaciones.

**Diagnóstico** (repitiendo la edición con su texto):
- Con esa frase **sola**, el modelo hacía la lista perfecta.
- Dentro de un bloque de ~100 palabras, se limitaba a limpiar. Un modelo pequeño con mucho texto delante se vuelve conservador.
- Los párrafos que sí proponía se los quitaba el código (`keepOnlyListBreaks`), porque en otra prueba ponía cada frase en un párrafo.

**Cambios:**
- **Pasada de listas.** `ListCandidates` detecta en el código las frases con tres o más elementos ("a, b y c", con la coma de Oxford o con tres comas o más). No cuenta las palabras entre comillas ni las frases como "Hola, Marta, buenos días". Cada candidata va al modelo **sola** y con instrucciones propias, cortas y con ejemplos (`EditorPrompt.listInstructions`), incluidos dos ejemplos de lo que **no** es una lista: palabras citadas y dos frases unidas por "y". Las instrucciones generales no bastaban: con la frase sola, el modelo seguía dejando las comas. La lista se acepta solo si pasa `EditGuard` y si sus elementos son reales; un "- del" suelto delata una frase partida (`isPlausibleList`).
- **Párrafos del modelo.** Se conservan, y solo se unen los de una sola frase corta (menos de 12 palabras, `tidyParagraphs`).

| Batería (modo `pipeline`, el de la app) | Antes | Ahora |
|---|---|---|
| Listas correctas, casos inventados | 4/6 | **6/6** |
| Listas inventadas | 0 | **0** |
| Textos limpios intactos | 5/6 | 5/6 |
| Listas correctas, dictados reales | 1/3 | 2/3 |

Los dos casos trampa (una corrección citada y una palabrota citada) siguen sin convertirse en lista.

### El editor es opcional

El autor dejó claro que la app es, ante todo, para dictar, y que 3,6 GB de memoria no pueden ser obligatorios. Quedó así:
- **La descarga es opcional** y el modelo se puede borrar desde Ajustes, con confirmación.
- **Se activa y se desactiva** en Ajustes y en el menú de la barra superior, para soltar la memoria cuando otra app la necesita (Photoshop, por ejemplo). Al desactivarlo se libera al momento. *Nota (0.2.2): hasta esa versión no era así. Al soltar el modelo, MLX guardaba su memoria en una reserva propia y no la devolvía a macOS. Ahora se vacía esa reserva cada vez que se suelta el modelo ([incidencia 0002](../incidencias/0002-memoria-del-editor-no-se-liberaba.md)).*
- **Sin dictar, la memoria se libera a los 2 minutos**, antes eran 5. Volver a cargarlo cuesta 1–2 s, que se solapan con el habla.
- **Ajustes explica** la memoria, el tiempo extra y dónde está el modelo.

### Tercera ronda: la estructura la decide quien lee el texto entero (2026-12-02)

Con la segunda ronda, el autor juzgó el resultado peor que un párrafo único:
- **saltos sin sentido**, solo porque se paraba a pensar;
- **minúsculas al empezar una frase**;
- **una "lista" de dos frases largas**;
- **una pregunta con contenido borrada**.

**Diagnóstico:** Whisper no había puesto ningún salto, todos eran del editor. Al conservar sus párrafos **dentro de cada trozo**, cortaba ideas sin ver el texto completo. El principio del autor: la estructura debe darla alguien que lea y entienda el contexto, porque una pausa puede ser cambio de tema o alguien pensando.

**Cambios, con el mismo modelo y sin más memoria:**
- **Por trozos, el editor solo limpia:** muletillas, signos y listas reales. Sus párrafos se descartan (`TextStructure.cleanUnitEdit`).
- **Pasada de estructura al soltar.** El modelo lee el dictado entero con las frases numeradas y responde solo qué frases empiezan un párrafo ("4, 9"); no puede tocar palabras. El código aplica límites (`TextStructure.paragraphs`):
  - párrafos de al menos 25 palabras;
  - nunca antes de una frase en minúscula;
  - las listas, siempre aparte.

  Con el editor activado, las pausas ya no deciden los párrafos. Solo se aplica a partir de 60 palabras.
- **Listas débiles a prosa.** Una lista de menos de tres elementos, o de frases largas, vuelve a ser prosa (`unwrapWeakLists`).
- **Mayúsculas** al empezar cada frase, párrafo y línea (`capitalizeSentenceStarts`).
- **Protección de contenido.** Si la edición borra entera una frase o pregunta de 4 palabras o más, se rechaza y se pega lo transcrito en ese trozo (`EditVerifier.removedSentence`). Las coletillas cortas ("¿vale?", "¿sabes?") sí se pueden quitar.
- **Sin editor, pausas más estrictas.** Abren párrafo solo si duran 2 s y el párrafo anterior ya tiene 25 palabras (antes, 1,2 s sin mínimo).

**Resultado:**
- El dictado de queja del autor, pasado por el flujo nuevo, sale en párrafos donde cambia la idea, sin minúsculas sueltas y sin listas falsas.
- El audio en tres idiomas sale en 4 párrafos, uno por idioma y tema.
- Espera al soltar con el editor: 2,1–3,3 s, porque la pasada de estructura suma ~0,5–1 s. Sin editor: 0,75 s.

### Valoración honesta

Un modelo de 4B en local no llega al nivel de Wispr Flow, que reescribe con un modelo grande en la nube. Cada mejora acerca, pero también abre casos nuevos en los que falla. El autor puso el límite: no más modelos, ni más memoria, ni más complejidad. Por eso el editor queda **opcional**, y la versión base (Whisper, ~0,2 GB de memoria, gratis y sin internet) se considera suficiente para el objetivo de la app: ahorrarse escribir de forma barata y ligera.

### Consecuencias de la implementación

- **La app pasa de ~5 MB a 57 MB**, por MLX y sus shaders de Metal. El modelo no va dentro: se descarga aparte.
- **Para compilar hace falta el Metal Toolchain de Xcode** (`xcodebuild -downloadComponent MetalToolchain`). Sin él, el script de compilación se detiene con un mensaje claro.
- **La integración continua pasa a la imagen `xcode-27` de GitHub.** `mlx-swift-lm` requiere Swift 6.2, y además el SwiftPM de Xcode 26 no compila los shaders de Metal de MLX (se probó: la app se quedaba sin `default.metallib`); el de Xcode 27 sí.
- **La espera al soltar sube ~1,2 s** con el editor activado, porque el último trozo se transcribe y se edita. Se puede desactivar en Ajustes.
- **Pendiente:**
  - las palabras clave, porque el verificador ya admite la lista;
  - validar los umbrales con dictados reales.
