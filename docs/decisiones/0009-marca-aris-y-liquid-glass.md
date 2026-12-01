# 0009. Identidad de Aris Multimedia, menú lateral y Liquid Glass (sustituida en parte)

- **Fecha**: 2026-11-30
- **Estado**: Sustituida en parte por la [ADR 0010](0010-identidad-propia-y-controles-nativos.md) el mismo día. Se mantienen el menú lateral, el modo oscuro y Liquid Glass. Se descartan la marca de Aris como identidad de la app y la firma destacada.
- **Proyecto**: Dictado por voz

## Contexto

Con la app ya en uso diario, el usuario pidió cinco cosas:
- adoptar el lenguaje visual del macOS nuevo (Liquid Glass);
- un menú para moverse por la app;
- una explicación de cómo funciona;
- firmarla como autor ("Desarrollado por", con arismultimedia.com, su estudio y marca personal);
- poder elegir modo oscuro, y en general más identidad, tomando como referencia su web.

La web publicada (`NEW ARIS/web`, Next.js) tiene un sistema de diseño explícito en `globals.css`:
- **Colores:** crema `#F5F1EA`, crema-2 `#EFEAE0`, tinta `#1A1815` y rojo de marca `#E8553D`.
- **Tipografías:** Geist para el texto y Syne para los titulares.
- **Componentes:** botones en forma de píldora, *eyebrows* en mayúsculas espaciadas y bloques oscuros "tinta".

La paleta de la ADR 0007 (papel cálido y acento coral) ya era casi la misma.

## Opciones consideradas

1. **Mantener la página única y añadir un pie con créditos y un selector de tema.** Es poco trabajo, pero no hay sitio para explicar cómo funciona y la ventana se satura.
2. **Ventana de Ajustes aparte** (escena `Settings` de SwiftUI) y la página principal intacta. Es lo estándar en macOS, pero reparte la app en dos ventanas y no resuelve la explicación ni la firma.
3. **Menú lateral (`NavigationSplitView`)** con cuatro secciones: Dictados, Cómo funciona, Ajustes y Acerca de. Al compilar con el SDK de macOS 26 o posterior, el menú lateral usa Liquid Glass sin código extra.

Para las tipografías:
1. **San Francisco del sistema.** Es nativa, pero no tiene la identidad de la marca.
2. **Geist y Syne incluidas en la app.** Tienen licencia SIL OFL, que permite incluirlas en software gratis, y pesan unos 300 KB. Se registran solo para el proceso con `CTFontManagerRegisterFontURLs`.

## Decisión

- **Menú lateral con cuatro secciones.**
  - La firma va al pie del menú lateral: el logo de Aris, "Adrià León Aris" y el enlace.
  - "Acerca de" recrea el bloque oscuro de la web, con su *eyebrow* y su botón en píldora.
  - Los menús de macOS "Acerca de Dictado", "Ajustes…" (⌘,) y "Ayuda" abren la ventana en la sección correspondiente.
- **Liquid Glass solo en la capa de controles:** menú lateral, buscador y botones (`.glass` y `.glassProminent` con el rojo de la marca). Es lo que recomienda Apple: el cristal es para lo que flota sobre el contenido. El contenido (cifras e historial) sigue en tarjetas sólidas, que se leen mejor.
- **Tipografías:** Syne en los titulares y Geist en el texto. Las cifras van en Geist, porque los números de Syne se leen mal en tamaños medianos (el "1" parece una bandera). Los controles del sistema (interruptores, selectores) conservan San Francisco.
- **Apariencia:** Sistema, Claro u Oscuro, en Ajustes y en el menú de la barra superior. Se aplica con `NSApp.appearance`. Cada color de `Theme.swift` tiene su versión oscura, que usa la tinta de la marca como fondo.

## Por qué

- **Identidad sin perder lo nativo.** La ventana parece de la misma marca que la web, pero se comporta como una app de macOS: menú lateral de cristal, ⌘, para los ajustes y el modo oscuro del sistema.
- **La firma es parte del portfolio.** Quien abra la app sabe quién la hizo y llega a la web con un clic.
- **Compatible hacia atrás.** El código de Liquid Glass va detrás de `#if compiler(>=6.2)` y `if #available(macOS 26.0, *)`. En macOS 14 y 15, y en la CI con Xcode 16, se usan los botones y las tarjetas clásicos.

## Consecuencias

- Las capturas del portfolio (`--render-assets`) no pueden dibujar el cristal, porque necesita el servidor de ventanas en pantalla. En ellas el menú lateral sale gris liso. Las capturas reales de Liquid Glass tendrán que hacerse a mano.
- La ventana pasa de 740 a 960 puntos de ancho por defecto, con un mínimo de 820, para que quepa el menú lateral.
- El nombre de la ventana guardada cambia (`DictadoMainWindow2`), para que no herede el tamaño antiguo.
- Las fuentes y sus licencias van en `Resources/Fonts/` y se citan en `THIRD_PARTY_LICENSES.md`. El logo de Aris (`Resources/ArisLogo.svg`) es del autor.
