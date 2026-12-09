# Prompt: actualizar Dictado en el portfolio (Astro)

Copia todo lo que hay debajo de la línea y pásaselo a quien mantiene el portfolio.

---

Actualiza en mi portfolio todo lo que habla de **Dictado**: la tarjeta de la sección de proyectos y, si existe, su página de proyecto. Si la página no existe, créala siguiendo el estilo del resto del portfolio. Todo en castellano. No inventes cifras ni funciones: usa solo lo que hay aquí.

## Novedad: versión 0.2.2 (2026-12-09)

Si ya aplicaste la 0.2.1, solo hay que añadir esto:

- **Versión:** donde ponga "v0.2.1" (o "v0.2"), pasa a "v0.2.2".
- **En "Algunas cosas solo aparecieron al usar el producto real"**, añade un punto:

  > **Apagar la IA no devolvía la memoria.** La limpieza con IA se puede apagar para recuperar memoria, pero al hacerlo Dictado seguía ocupando unos 2,5 GB. El código soltaba el modelo correctamente; el problema estaba debajo. MLX, la librería que lo ejecuta en la GPU, guarda la memoria que se libera en una reserva propia para reutilizarla y no la devuelve a macOS. Escribí una prueba que carga el modelo, lo suelta y mide la memoria en cada paso: la memoria activa bajaba a cero, pero 2,4 GB se quedaban en esa reserva. El primer arreglo, vaciar la reserva al soltar el modelo, pasó la prueba una vez y falló la siguiente: a veces la memoria llegaba a la reserva un instante después de vaciarla. El arreglo final pone la reserva a cero mientras el modelo no está cargado, así que la memoria vuelve a macOS aunque llegue tarde. En seis liberaciones seguidas, Dictado bajó de unos 2,6 GB a menos de 220 MB.

- **Si hay un apartado de cifras**, puedes añadir: *al apagar la IA, la memoria baja de ~2,6 GB a menos de 220 MB al momento (medido en seis liberaciones)*.
- **En "La historia"** puedes usar la lección: *"liberar" en el código no es liberar en el sistema, y una medición buena no prueba un arreglo: hay que repetirla*.
- **Enlace al informe:** https://github.com/aris-multimedia/dictado/blob/main/docs/incidencias/0002-memoria-del-editor-no-se-liberaba.md

## Versión 0.2.1 (2026-12-08)

Si el portfolio todavía describe la v0.2, añade también esto:
- **En "Algunas cosas solo aparecieron al usar el producto real"**, añade un punto:

  > **La píldora desaparecía después de un reposo.** El dictado seguía funcionando, pero la píldora no salía en ninguna pantalla. Sin poder capturar la pantalla, leí el estado de la ventana en el servidor de ventanas de macOS: estaba "mostrada", pero en escritorios (Spaces) que nadie miraba. Al despertar, macOS renueva los escritorios, y la app, que creaba la ventana una sola vez, confiaba en que seguía visible. Ahora la recoloca en cada dictado, la reconstruye si no está en el escritorio activo y anota dónde la pone.

- **En "La historia"** puedes usar la lección: *no confiar en el estado que la app guarda sobre el sistema; una app que vive días en segundo plano tiene que volver a comprobar su sitio en cada uso*.
- **Enlace al informe:** https://github.com/aris-multimedia/dictado/blob/main/docs/incidencias/0001-pildora-invisible-tras-reposo.md

## Qué es Dictado

Una app de dictado por voz para Mac, gratis y de código abierto:
- Mantienes pulsada una tecla (⌥ derecha), hablas y el texto aparece escrito en la app que tengas delante.
- La transcripción se hace en el propio Mac, con el modelo Whisper en el Neural Engine del chip, así que el audio no sale del ordenador.
- No hay cuenta ni suscripción.

La hice para sustituir una herramienta de pago que mandaba la voz a la nube.

## Qué ha cambiado (versión 0.2)

1. **Transcribe mientras hablas.** Corta el audio en las pausas naturales y transcribe cada trozo en segundo plano. Al soltar la tecla solo queda el último. Un dictado de 5 minutos tardaba ~16 s en aparecer; ahora, menos de 1 s.
2. **Párrafos.** Se separan según las pausas, pero solo cuando ya hay un párrafo con cuerpo. Una pausa para pensar no parte una frase.
3. **Limpieza con IA, opcional.** Un segundo modelo, Qwen3.5 4B, que también corre en el Mac:
   - quita muletillas y correcciones sobre la marcha ("el martes, ah no, el miércoles" → "el miércoles");
   - pone en lista lo que se enumera;
   - decide los párrafos leyendo el texto entero.

   **No puede inventar.** Cada edición se comprueba en código antes de pegarla: solo puede quitar palabras y cambiar el formato. Si cambia o añade alguna, se restaura lo dictado.

   Es opcional porque cuesta: 3 GB de descarga y unos 3,6 GB de memoria mientras se dicta. Se activa y desactiva desde Ajustes o desde el menú de la barra superior.

## Cifras que se pueden usar (todas medidas)

- **Velocidad:** menos de 1 s al soltar la tecla, aunque se hayan hablado 5 minutos (antes, 16,5 s con 5 min 31 s de audio).
- **Transcripción:** ~0,6 s para una frase de 5 s. Whisper large-v3 turbo comprimido a 632 MB, en el Neural Engine.
- **Elección del motor:** 618 ms frente a 1.005 ms de la alternativa (whisper.cpp).
- **Idiomas:** castellano, catalán e inglés, mezclados en la misma frase.
- **Limpieza con IA, elección del modelo:** 5 modelos comparados con una batería de 30 casos. El elegido acierta 6/6 listas, no inventa ninguna y el 100 % de lo que pega contiene solo palabras dictadas.
- **Calidad del código:** 94 tests automáticos, 13 decisiones técnicas documentadas (ADR).
- **Coste:** 0 €.

## La historia (para la página del proyecto)

Lo interesante para un puesto de Forward Deployed Engineer es el criterio, no solo el resultado:
- **Medir antes de optimizar.** El historial de la propia app guarda la latencia de cada dictado. Con esos datos se vio que la espera crecía unos 2,5 s por minuto hablado.
- **Benchmark antes de decidir.** El motor de transcripción y el modelo del editor se eligieron con datos (5 candidatos y la misma prueba para todos), no por intuición.
- **Que la IA no pueda inventar, en lugar de pedirle que no lo haga.** Un verificador en código y una reparación que conserva el trabajo útil del modelo.
- **El benchmark encontró un fallo oculto:** la versión anterior perdía un párrafo entero en dictados que mezclaban idiomas.
- **Medir lo que ve el usuario (v0.2.2).** Al apagar la IA, la memoria no bajaba. El código soltaba el modelo, pero la librería de GPU se quedaba los 2,4 GB en una reserva propia. Una prueba repetible lo demostró antes de tocar nada; repetirla destapó una carrera en el primer arreglo. El final baja la memoria de ~2,6 GB a menos de 220 MB.
- **Diagnosticar sin adivinar (v0.2.1).** La píldora desaparecía tras un reposo. Antes de tocar código se demostró la causa con los metadatos del servidor de ventanas: la ventana estaba "visible" en escritorios que nadie miraba. Informe: https://github.com/aris-multimedia/dictado/blob/main/docs/incidencias/0001-pildora-invisible-tras-reposo.md
- **Saber dónde parar.** Un modelo pequeño en local no llega al nivel de los servicios en la nube. En lugar de añadir modelos más grandes y más memoria, el editor quedó como extra opcional y la versión base sigue siendo ligera.

## Enlaces

- **Web de la app** (botón principal, "Ver en directo"): https://dictado-mac.vercel.app
- **Código:** https://github.com/aris-multimedia/dictado
- **Descarga (última versión):** https://github.com/aris-multimedia/dictado/releases/latest
- **Decisiones técnicas:** https://github.com/aris-multimedia/dictado/tree/main/docs/decisiones
- **Mediciones:** https://github.com/aris-multimedia/dictado/blob/main/docs/benchmark.md

## Recursos (imágenes y vídeos)

Todo está publicado. Puedes enlazarlo o descargarlo y alojarlo en el portfolio.

| Recurso | Para qué | Dónde |
|---|---|---|
| Vídeo completo, 32 s, sin textos | Vídeo de la página del proyecto | https://dictado-mac.vercel.app/video/dictado-demo.mp4 (póster: `/video/dictado-demo-poster.jpg`) |
| Vídeo corto en bucle, 15 s | Cabecera o tarjeta (autoplay, mudo, en bucle) | https://dictado-mac.vercel.app/video/dictado-hero.mp4 (póster: `/video/dictado-hero-poster.jpg`) |
| GIF del dictado | Donde no se pueda usar vídeo | https://raw.githubusercontent.com/aris-multimedia/dictado/main/docs/portfolio/img/demo.gif |
| Capturas de la app, modo oscuro (preferidas) | Galería | `https://raw.githubusercontent.com/aris-multimedia/dictado/main/docs/portfolio/img/v0.2/` + `app-dictados-oscuro.png`, `app-ajustes-oscuro.png`, `app-limpieza-oscuro.png`, `app-como-funciona-oscuro.png`, `app-acerca-oscuro.png` |
| Capturas en claro | Para alternar | Misma carpeta: `app-dictados-claro.png`, `app-ajustes-claro.png` |
| Mockups de la web en dispositivos Apple | Imagen de la tarjeta y galería | Local: `~/Desktop/Capturas portfolio/mockups-apple/01-dictado-modo-oscuro/` (preferidos) y `01-dictado/` |

**Notas sobre los recursos:**
- El vídeo y el GIF son animaciones generadas con las vistas reales de la app y datos de ejemplo, no una grabación de pantalla. Si los describes, no digas "grabación real".
- Los mockups usan los marcos oficiales de Apple: se pueden publicar las imágenes exportadas, pero no los marcos sueltos.
- Prefiero el modo oscuro en las capturas.

## Estructura sugerida para la página del proyecto

1. **Cabecera:** nombre, una línea ("Dictado por voz para Mac: local, rápido y gratis"), vídeo corto en bucle y botones "Ver en directo" y "Código".
2. **El problema y las restricciones:** rápido (~1 s), privado (el audio no sale del Mac), gratis.
3. **Cómo funciona:** los tres gestos (mantener ⌥, manos libres, Esc) y la transcripción mientras se habla.
4. **Limpieza con IA:** qué hace, por qué no puede inventar y por qué es opcional (memoria).
5. **Decisiones y mediciones:** las cifras de arriba y los descartes (whisper.cpp, el modelo de Apple, modelos más grandes).
6. **Galería:** capturas en oscuro y mockups.
7. **Stack:** Swift, SwiftUI y AppKit, WhisperKit (Whisper large-v3 turbo), MLX (Qwen3.5 4B), SQLite y Astro en Vercel para la web.

Respeta el estilo visual del portfolio y no añadas recursos decorativos que no estén en el resto de proyectos.
