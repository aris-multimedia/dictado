# 0008. Listas con el modelo local de Apple, verificadas por código (descartada)

- **Fecha**: 2026-11-30
- **Estado**: Descartada tras probarla y revertida el mismo día (ver "Revisión" al final). La idea se retomó con otro enfoque en la v0.2: la [ADR 0013](0013-editor-de-texto-con-ia.md) añade la limpieza con IA como opción, con un modelo distinto (Qwen3.5 4B) y un verificador en código.
- **Proyecto**: Dictado por voz

## Contexto

En el uso real, el usuario dictó una lista de la compra y le llegó como una frase con comas. No es un error de transcripción. Whisper se entrenó con subtítulos y solo produce prosa puntuada: nunca hace listas ni saltos de línea. Wispr Flow las consigue pasando el texto por un segundo modelo de lenguaje.

La ADR 0003 dejó fuera de la v1 cualquier modelo de lenguaje por la latencia. El usuario propuso que un segundo modelo local procesara el texto, con la duda de si la latencia se notaría demasiado.

## Opciones consideradas

1. **Reglas fijas y comandos de voz** ("nueva línea", "dos puntos y elementos"): no añaden tiempo y son predecibles, pero obligan a hablar de una forma concreta. El usuario las descartó.
2. **Un modelo local descargado aparte** (Ollama o MLX con un modelo pequeño): flexible, pero son 1–2 GB más de descarga y otro proceso en memoria.
3. **El modelo de Apple Intelligence (framework `FoundationModels`) reescribiendo el texto.** Ya viene en macOS, es gratis y funciona en el Mac. Se midió con tres frases:
   - hizo la lista de la compra, pero metió la frase introductoria en el primer guion (2,1 s);
   - quitó "primero, segundo, tercero" (0,6 s);
   - **se inventó una lista** con frases que no se habían dictado a partir de una instrucción para Claude Code (1,0 s).
4. **El modelo de Apple solo propone una estructura, y el código la verifica.** Con *guided generation* (`@Generable`), el modelo devuelve tres campos: si es una lista, la frase que la introduce y los elementos. Antes de pegar, el código comprueba que el resultado usa exactamente las palabras dictadas: ninguna inventada y ninguna perdida. Si no, se pega el texto original.

## Decisión

Opción 4. Se activa con el interruptor **Formatear listas**, encendido por defecto, y solo si Apple Intelligence está disponible.

## Por qué

- **Fiable por diseño.** La comprobación vive en `DictadoCore/ListFormatter` y la cubren 9 tests, incluidos los fallos reales del modelo: frase repetida, palabras inventadas, frases perdidas y ordinales eliminados. Si el modelo quita "primero, segundo…", se genera una lista numerada (1., 2., 3.), que conserva el orden sin inventar nada.
- **La latencia solo la pagan las listas:**
  - Una comprobación barata (dos comas o más, una coma seguida de "y", dos puntos u ordinales) decide si se consulta al modelo. Las instrucciones sin enumeración, como la mayoría de dictados a Claude Code, no esperan nada.
  - El modelo se precarga mientras hablas (`prewarm`), así que no se paga su carga al terminar.
  - Hay un tiempo máximo de 1,5 s: si se supera, se pega el texto sin formato.
- **Coste cero y privacidad intacta.** No hay descarga extra ni red: el modelo es parte de macOS.

## Medidas (Apple M5, macOS 27.2, tres repeticiones por frase con `Dictado --format`)

| Dictado | Resultado | Tiempo extra |
|---|---|---|
| "Tengo que comprar huevos, harina, leche, pan y agua." | `Tengo que comprar:` + 5 guiones | 0,95–1,25 s |
| "Para mañana: primero revisar el PR de Laura, segundo…" | 3 guiones con los ordinales | 1,1–1,3 s |
| "Per al sopar necessitem tomàquets, ceba, all i oli d'oliva." | Lista en catalán | 1,2 s |
| "The release needs three things: updated docs, a changelog…" | Lista en inglés | 0,85 s |
| "Revisa el README, corrige las faltas y sube los cambios…" | Sin cambios: es una instrucción, no una lista | 0,6 s |
| "Compra huevos, harina y leche. Luego te llamo…" | Sin cambios: la lista perdería la segunda frase | 0,8 s |
| "Refactoriza el servicio de pagos… y añade un test…" | Sin cambios, sin consultar al modelo | 0 ms |

## Consecuencias

- Los dictados que *parecen* listas, pero no lo son, pagan unos 0,6 s de consulta. Si molesta, se puede afinar la comprobación previa.
- Requiere macOS 26 o posterior con Apple Intelligence activado. En otro caso, el interruptor se desactiva con el motivo y la app funciona como antes. En CI (macOS 15) el código se compila sin el framework gracias a `#if canImport(FoundationModels)`.
- La latencia que se guarda en el historial incluye este paso.
- Queda para más adelante procesar mientras se habla: WhisperKit puede transcribir por trozos durante el dictado, y así al soltar la tecla solo quedaría el último.
- **Lección para la entrevista:** un modelo de lenguaje no es fiable reescribiendo texto que el usuario no va a revisar. Pedirle una estructura y verificarla con código convierte una salida probabilística en una garantía.

## Revisión (2026-11-30, el mismo día): descartada

Se implementó tal cual. En la primera prueba real, el usuario leyó varios ejemplos seguidos en **un único dictado**, con los títulos incluidos. La verificación hizo lo que debía: un texto con varias frases no es una lista, así que lo pegó sin formato. Desde fuera, parecía que la función no hacía nada.

La conclusión fue de producto, no técnica: **el destinatario habitual de los dictados es un modelo de lenguaje** (Claude Code), que entiende igual una enumeración con comas que con guiones. Formatear listas añadía cerca de 1 s y más código para mantener, a cambio de algo que el lector final no necesita. Se revirtió el código (`ListFormatter`, `SmartFormatter`, el interruptor y el modo `--format`) y se volvió a los 22 tests.

Qué queda de valor:
- **Las medidas de esta ADR**: el modelo de Apple tarda 0,6–1,3 s con frases cortas y, si se le deja reescribir, se inventa texto.
- **El patrón**: pedir una estructura (*guided generation*) y verificarla con código. Sirve si algún día hace falta formatear, por ejemplo con modos según la app.
- **Lección para la entrevista:** que algo funcione técnicamente no significa que el usuario lo necesite. Preguntar quién lee el resultado habría ahorrado la implementación: aquí no lo lee una persona, sino otro modelo.
