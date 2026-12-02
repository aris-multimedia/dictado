# 0011. Web del producto con Astro en Vercel

- **Fecha**: 2026-12-01
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

Con la app publicada en GitHub (v0.1.0), el usuario pidió una web propia del producto. Debía hacer cinco cosas:
- explicar la app a cualquier persona, no solo a desarrolladores;
- permitir descargarla;
- incluir la documentación de instalación;
- tener la identidad de Dictado (colores, tipografía, estilo);
- mencionar al autor.

Más adelante, la página de caso de estudio del portfolio personal enlazará a esta web con un botón "Ver en directo".

**Restricciones:**
- Coste cero.
- Nada que contradiga el argumento de privacidad de la app.
- Mantenimiento mínimo: publicar una versión nueva de la app no debería obligar a tocar la web.
- Accesibilidad AA, que es la especialidad del autor.

## Opciones consideradas

**Tecnología**
1. **HTML estático a mano**, como el portfolio actual. No tiene dependencias, pero sin componentes la página se vuelve un único archivo enorme y las imágenes no se optimizan.
2. **Next.js.** Es lo que el autor usa con sus clientes, pero trae servidor, React en el navegador y más JavaScript del necesario para una página informativa.
3. **Astro, salida estática.**
   - Usa componentes en el código, pero entrega HTML y CSS sin framework en el navegador.
   - Optimiza las capturas a WebP en varios tamaños.
   - El autor ya lo usó en Pádel Objetivo.

**Alojamiento**
1. **GitHub Pages.** Es gratis, pero no permite cabeceras HTTP propias, como la política de seguridad de contenido.
2. **Vercel, plan Hobby.** Es gratis para proyectos personales y publica solo en cada *push*. Permite cabeceras propias y una URL de vista previa por cada cambio.

**Dónde vive el código**
1. **Repositorio aparte.** Queda más separado, pero obliga a duplicar vídeos y capturas y a coordinar versiones entre dos repos.
2. **Carpeta `site/` en el mismo repositorio.** Producto, documentación y web viajan juntos. Vercel compila solo esa carpeta (`rootDirectory: site`).

**Enlace de descarga**
1. **Enlace fijo a la página de versiones de GitHub.** No hay que mantenerlo, pero añade un clic y una página técnica antes de la descarga.
2. **Leer la última versión de la API de GitHub al compilar.**
   - El botón apunta directamente al `.dmg`, y la versión y el tamaño salen de la misma respuesta.
   - Si la API falla (límite de peticiones, red), se usan unos valores de reserva y la compilación no se rompe.

## Decisión

- **Web estática con Astro 7** en `site/`, publicada en Vercel como proyecto `dictado-mac` en https://dictado-mac.vercel.app.
- El proyecto se creó por la API de Vercel, enlazado al repositorio de GitHub con `site/` como raíz.
- El botón de descarga se genera al compilar a partir de la última versión de GitHub (`src/lib/release.ts`).
- Por ahora la web está solo en castellano.

**Identidad y diseño**
- **Paleta:** la de `Theme.swift`, es decir, papel cálido `#F6F3EE`, tinta `#1C1A18` y el coral `#EE5A3B` del icono. Tiene modo oscuro según la preferencia del sistema.
- **Tipografía:**
  - Instrument Serif solo en los titulares, alojada en la propia web (`@fontsource`).
  - Para el texto, la fuente del sistema. En un Mac es San Francisco, la misma que la app, así que la web y la app se leen igual.
- **Accesibilidad:** el coral de la marca sobre papel da un contraste de 3,1:1 y no llega a AA. En modo claro se usan dos variantes más oscuras:
  - `#BF3A20` para texto y enlaces (4,9:1);
  - `#C93F23` como fondo del botón, con texto blanco (5,0:1).

  El coral original se queda para lo decorativo: iconos, barras y la onda. En modo oscuro el coral original cumple (5,1:1).
- **Píldora:** réplica en CSS de la píldora de grabación de la app, en lugar de imágenes.
- **Demo interactiva** ("Pruébalo sin instalar nada"):
  - Al mantener la ⌥ derecha, o un botón en pantalla, reproduce los estados reales de la app: grabando, manos libres con ⌥ + espacio, Esc para descartar, toque corto ignorado, transcribiendo y pegado.
  - Pega frases de ejemplo.
  - No usa el micrófono, y se dice claramente que es una simulación.
- **Vídeo:** en la v0.1, grabación real del autor. Desde la v0.2, animación generada con las vistas reales de la app y datos de ejemplo (`scripts/render-film.sh`): 15 s en bucle en la portada y 32 s completos más abajo. Se dice así en el pie del vídeo.

**Privacidad y seguridad de la web**
- **Sin analítica ni cookies.** Lo que mide el interés por la app es el contador de descargas de cada versión en GitHub (`download_count` en la API).
- **Todo se sirve desde el propio dominio:** fuentes, vídeo e iconos (SVG insertados al compilar). No hay peticiones a terceros.
- **Cabeceras en `site/vercel.json`:**
  - CSP con `default-src 'self'`;
  - `Permissions-Policy` que bloquea micrófono y cámara;
  - `X-Frame-Options: DENY`, `nosniff` y `Referrer-Policy`.

## Por qué

- **Coherencia con el producto.** Una app cuyo argumento es "tu voz no sale de tu Mac" no puede tener una web llena de rastreadores. La propia web demuestra la promesa: no se conecta a nadie más.
- **El paso que más usuarios pierde es la instalación.** La app no está notarizada (99 $/año), y macOS la bloquea la primera vez. Por eso:
  - la portada lo explica en el paso 3 con el porqué;
  - hay una guía completa en `/instalar/` con problemas frecuentes, actualización, desinstalación y compilación desde el código.
- **Probar antes de instalar.** La demo interactiva transmite el gesto (mantener, hablar, soltar) mejor que cualquier texto, y convierte la visita en una pequeña experiencia del producto.
- **Mantenimiento cero al publicar versiones.** Al leer la versión de GitHub, publicar un `.dmg` nuevo solo requiere volver a compilar la web.
- **Mismo repositorio, una sola historia.** Quien llega desde el portfolio encuentra código, decisiones, benchmark y web en un solo sitio.

## Consecuencias

- **Una versión nueva de la app no se refleja hasta que la web se vuelve a compilar.** Cualquier *push* al repositorio lo hace. Si hiciera falta, se puede añadir un *deploy hook* de Vercel que se dispare al publicar una versión.
- **La CSP permite `'unsafe-inline'` en scripts y estilos**, porque Astro inserta en la página los scripts pequeños. El riesgo es bajo: la web no tiene formularios, ni datos de usuario, ni contenido de terceros. Se puede endurecer con *hashes* si algún día cambia eso.
- **Riesgo aceptado: `picomatch` 4.0.7**, una dependencia indirecta de Astro.
  - Snyk la marca con severidad media (CVE-2026-138148).
  - No hay versión corregida a 2026-12-01.
  - Solo se ejecuta al compilar, con patrones escritos por el autor, y nunca llega al navegador ni a un servidor.
  - Hay que revisarlo cuando Astro o `picomatch` publiquen una versión nueva.
- **Las capturas son las generadas por `--render-assets`**, con datos ficticios. La ventana de Ajustes y Liquid Glass reales quedarían mejor con capturas a mano.
- **Inglés pendiente.** La estructura permite añadir `/en/` con el sistema de idiomas de Astro.
- **El dominio es un subdominio gratuito de Vercel.** Si se compra uno propio (~10 €/año), basta con añadirlo al proyecto y actualizar `site` en `astro.config.mjs`.
