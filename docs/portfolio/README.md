# Notas para la página de portfolio

**Para verlo en marcha:** la [web del producto](https://dictado-mac.vercel.app) tiene la demo, el vídeo y las capturas. La página de caso de estudio se publicará en el portfolio personal del autor.

Material en bruto para redactar la página pública del proyecto y la explicación de 3 minutos. Se va ampliando en cada sesión.

## Imágenes (`img/`)

Todas se generan con `scripts/render-assets.sh` a partir de las vistas SwiftUI reales de la app, con datos ficticios. Si cambia el diseño, se regeneran con un comando y siguen siendo fieles.

| Archivo | Para qué sirve en la página |
|---|---|
| `hero.png` (2880×1800) | Imagen principal: escritorio con un agente recibiendo un dictado y la píldora en manos libres |
| `pill-states.png` | Sección "cómo se usa": los cuatro estados con su explicación |
| `pill-push-to-talk.png`, `pill-hands-free.png`, `pill-transcribing.png`, `pill-done.png` | Cada estado suelto, con fondo transparente, para maquetar a tu gusto |
| `laptop-dictating.png` | La escena principal dentro de un portátil genérico (sin marca): dictando a un agente en manos libres |
| `laptop-main-window.png`, `laptop-main-window-dark.png` | La ventana principal real en el portátil, en claro y en oscuro |
| `main-window-mockup.png` | La ventana principal real (estado, atajos como teclas, cifras con la curva de latencia e historial con el icono de cada app) sobre el fondo del portfolio |
| `main-window-dark-mockup.png` | La misma ventana en modo oscuro |
| `section-howTo-mockup.png`, `section-settings-mockup.png`, `section-about-mockup.png`, `section-about-dark-mockup.png` | Las secciones Cómo funciona, Ajustes (formulario nativo) y Acerca de |
| `main-window.png`, `main-window-dark.png` | Las dos ventanas sin fondo, tal cual |
| `menu.png` | El menú de la barra superior |
| `app-icon.png` (1024×1024) | Icono de la app, para cabecera o tarjeta del proyecto |

Web del producto: https://dictado-mac.vercel.app (código en [site/](../../site/), decisión en la [ADR 0011](../decisiones/0011-web-del-producto.md)). Es el destino del botón "Ver en directo" de la futura página de caso de estudio del portfolio.

Grabado con la app real (2026-12-01, sin sonido; 72 s tras quitar el final, en el que se veía cómo se paraba la grabación): [video/demo.mp4](video/demo.mp4), comprimido a 1,4 MB. De él sale [img/demo.gif](img/demo.gif), los 19 s del dictado (píldora → transcripción → pegado → historial), que es el que se ve en el README. El original de QuickTime (`video/demo-original.mov`, 17 MB) se queda en local, fuera del repo. Para la página de portfolio falta una versión con voz en off según el guion de abajo.

## El relato en una frase

Construí una alternativa local y gratuita a Wispr Flow para Mac. Antes de escribir código medí los motores de transcripción, y los datos cambiaron dos decisiones que había tomado por intuición.

## Estructura propuesta para la página

1. **El problema** (30 s): dicto todo el día para hablar con Claude Code; la herramienta de pago envía el audio a la nube y cuesta dinero cada mes.
2. **Requisitos medibles**: ≤ 1 s de latencia, 0 €, el audio no sale del Mac, castellano + catalán + inglés mezclados.
3. **Las alternativas**: usar Handy, hacer un fork, Tauri, Swift... y por qué Swift (ADR 0002). Incluye el cambio de rumbo: empecé queriendo multiplataforma y lo descarté a conciencia.
4. **Medir antes de construir**: el benchmark y sus hallazgos (abajo). Es el centro de la historia.
5. **La arquitectura**: diagrama del README; destacar la máquina de estados del atajo y el problema de ⌥+2 = @.
6. **Seguridad y privacidad**: qué datos hay, dónde están, quién los ve.
7. **Resultados**: latencia real medida con mi voz, tests, CI, y que lo uso a diario (este texto se dictó con la app).
8. **Vídeo demo** (guion abajo).
9. **Qué haría después**.

## Hallazgos que cuentan bien en una entrevista

- **"La IA me recomendó whisper.cpp; los datos dijeron WhisperKit."** El ADR 0001 proponía whisper.cpp. Medido: ~1.000 ms frente a ~620 ms de WhisperKit, con la misma calidad. El ADR quedó como "sustituido" en lugar de borrarse: el historial de decisiones también es documentación.
- **El bug que no era un bug: el catalán traducido.** Para bajar la latencia de whisper.cpp probé a fijar el idioma. Bajaba a ~550 ms… pero Whisper *traducía* el catalán al castellano. Una optimización que rompe un requisito no es una optimización.
- **El fabricante no siempre acierta para tu caso.** El README de WhisperKit recomienda el modelo de 1,6 GB en Mac. Medido: igual de rápido y no más preciso que el de 632 MB. Elegí el pequeño: un tercio de descarga para el usuario.
- **El primer dictado era el doble de lento.** Al probar la app real, el primer dictado tardaba 1,4 s y los siguientes 0,6 s. Causa: el Neural Engine se "despierta" en la primera inferencia. Solución: una transcripción de calentamiento en silencio al cargar. Es el tipo de detalle que solo aparece cuando se mide el producto real, no el benchmark.
- **Alucinaciones de Whisper.** Con silencio, Whisper escribe "Subtítulos realizados por la comunidad de Amara.org" (se entrenó con vídeos subtitulados). Doble defensa: no se envía audio sin voz (umbral de energía) y se filtran frases conocidas. Pero sin filtrar "Gracias": es una frase real que la gente dicta.
- **El teclado español.** ⌥ derecho es el atajo, pero en teclado español ⌥+2 escribe "@". La pulsación es provisional 300 ms: si llega otra tecla, era una combinación y se deja pasar. El audio empieza a grabarse desde el primer milisegundo igualmente, para no perder la primera palabra.
- **El permiso que estaba activado y no funcionaba.** Primera prueba real: Accesibilidad activada y el atajo muerto, sin errores a la vista. En lugar de probar cosas al azar, leí los registros de `tccd` (el servicio de permisos de macOS): rechazaba la app porque la identificaba por el hash del binario, que cambia en cada compilación, y además tenía en caché una versión anterior. La solución de raíz fue un certificado de firma local gratuito (ADR 0006), y desde entonces el permiso sobrevive a cada recompilación. De paso descubrí que en macOS 27 el panel ya no se llama "Accesibilidad" sino "Control de dispositivos y acceso a datos", y lo añadí a la guía.
- **El diseño también se itera con el usuario.** Tras usarla un rato, el feedback fue estético: faltaban animaciones, quería ✓ a la derecha y ✗ a la izquierda (donde termina la vista y donde lo ponen otras herramientas) y "Transcribiendo" estaba descentrado. Rediseño: una sola píldora que cambia de forma con animaciones de muelle entre estados, onda simétrica que "respira" desde el centro con la voz y un ✓ breve al pegar. El retardo de 300 ms del atajo se mantuvo a propósito: evita que se dispare al usar ⌥ para otras cosas.
- **La app que parecía no abrirse.** Una app solo de barra de menús es invisible para quien la abre desde Finder: no hay ventana ni icono en el Dock, y en un MacBook el icono puede quedar tapado por la muesca. El usuario pensó que no funcionaba aunque llevaba un rato dictando con ella. Solución: al abrirla aparece una ventana con estado, atajos e historial, y el icono en el Dock mientras está abierta. Lo que para el desarrollador es obvio, para el usuario no existe.
- **La función que funcionaba y se quitó.** Whisper nunca hace listas, así que una lista de la compra llegaba con comas. Probé el modelo local de Apple: pidiéndole que diera formato al texto, a una instrucción para Claude Code le añadió frases que nadie había dicho. Al cambiar la pregunta (el modelo solo dice *si* es una lista y *cuáles* son sus elementos, y el código comprueba que no sobra ni falta ninguna palabra), acertaba en ~1 s. Lo implementé con tests… y en la primera prueba el usuario concluyó que no lo necesitaba: sus dictados los lee otro modelo, que entiende igual las comas. Se revirtió el mismo día y quedó documentado (ADR 0008). Lección: preguntar quién lee el resultado antes de construir.
- **La ventana que se movía sola.** Al abrir la app, todo el contenido oscilaba sin parar. El culpable era un adorno: el punto de estado parpadeaba con una animación infinita que arrancaba justo durante la primera maquetación de la ventana (el modelo aún cargaba, así que el punto estaba en naranja). SwiftUI aplicó esa animación infinita a todo lo que se colocó en ese momento. Se diagnosticó preguntando *cuándo* pasaba antes de tocar código, y se arregló calculando el parpadeo a partir del reloj.
- **Producto antes que portfolio.** El primer rediseño vistió la app con la marca personal del autor (colores, tipografías y una firma grande). Al verlo, la corrección fue clara: tenía que ser una app para cualquier usuario, con el nombre del autor solo como una mención pequeña. La versión final tiene identidad propia (el coral del icono como tinte de todos los controles nativos y una serif con carácter en los titulares) y deja la autoría en una línea en "Acerca de" (ADR 0010).
- **La identidad de la marca, en una app nativa (primer intento, sustituido).** La app adopta el sistema de diseño de arismultimedia.com: crema, tinta, rojo `#E8553D`, Syne y Geist. Se tomaron los valores directamente del CSS de la web, no a ojo. Liquid Glass se usa solo donde Apple lo recomienda, en los controles que flotan sobre el contenido, y el contenido sigue en tarjetas legibles. Un detalle que solo se ve probando: los números de Syne se leen mal en las cifras, así que ahí va Geist (ADR 0009).
- **Capturas que no mienten.** Las imágenes del portfolio no son un Figma aparte: la app tiene un modo `--render-assets` que dibuja sus propias vistas con datos ficticios. Si cambia el diseño, las imágenes se regeneran con un comando, y nunca aparecen dictados reales.
- **Seguridad aunque sea una app local.** Historial con permisos 600, consultas SQL con parámetros (con un test de inyección), el audio nunca toca el disco, checksums verificados de los modelos descargados.

## Cifras

| Dato | Valor |
|---|---|
| Latencia mediana (voz sintética, frase de ~5 s) | 620 ms |
| Latencia con mi voz, dictados de 10–20 s | 0,9–1,2 s |
| Latencia con mi voz, dictado de 35 s | 2,0 s |
| WER medio en 3 idiomas (voz sintética) | 3,2 % |
| Primera preparación del modelo | 116 s, una sola vez |
| Tamaño del modelo | 632 MB |
| Tests unitarios | 22 |
| Coste | 0 € |
| Primeros dictados reales | 4, en VS Code, todos en castellano y bien transcritos |

## Cómo se construyó con Claude Code

- Sesión de diseño conversacional: requisitos, alternativas y costes antes de escribir código.
- `CLAUDE.md` del portfolio obliga a documentar decisiones (ADR), diario y stack.
- Claude Code leyó el código fuente de WhisperKit para usar su API real en vez de inventarla, y comprobó los checksums de los modelos contra Hugging Face.
- Lógica separada en un módulo testeable; los tests se escribieron junto al código.
- Modo `--transcribe` para que el agente pudiera verificar la integración real sin micrófono ni permisos.
- Modo `--render-assets` para que el agente viera la interfaz que estaba diseñando (renderiza PNG, los revisa y corrige) sin pedir permiso de grabación de pantalla.
- Depuración con el registro del sistema (`log show`) en vez de prueba y error.
- La guía de estilo personal (evitar el "aspecto de IA") se aplicó también a los mockups: fondo cálido neutro, sin degradados violeta ni chips decorativos.
- *Pendiente: capturas del proceso (la conversación con el agente).*

## Guion del vídeo demo (60–90 s)

1. **(0–10 s)** Pantalla con VS Code y Claude Code abiertos. Voz en off: "Dicto todo el día. Esto es Dictado: local, gratis y en menos de un segundo".
2. **(10–25 s)** Mantener ⌥ derecho y dictar una instrucción para Claude Code. Se ve la píldora con las barras de nivel; al soltar, aparece el texto.
3. **(25–40 s)** Cambiar a WhatsApp Web o Notas y dictar en catalán. Luego una frase que mezcle castellano e inglés técnico.
4. **(40–55 s)** Modo manos libres (⌥ + Espacio), dictado largo, terminar con ⌥.
5. **(55–70 s)** Abrir el Historial: buscar un dictado anterior, mostrar la latencia mediana en el pie.
6. **(70–85 s)** Desactivar la wifi y dictar otra vez: "Funciona sin internet. El audio nunca sale del Mac".
7. **Cierre**: enlace al repo y a la explicación técnica.

Grabación: QuickTime (Archivo → Nueva grabación de pantalla) o OBS, ambos gratis. Mostrar las teclas pulsadas en pantalla ayuda; KeyCastr es gratuito y open source.
