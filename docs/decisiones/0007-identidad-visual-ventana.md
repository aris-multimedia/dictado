# 0007. Identidad visual propia para la ventana principal

- **Fecha**: 2026-11-30
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

La primera versión de la ventana usaba los componentes estándar de macOS: `List`, el buscador en la barra de título y fondo gris del sistema. Funcionaba, pero parecía una ventana de Ajustes cualquiera. El usuario pidió dos veces "hacerla más bonita". Además, el icono y las imágenes del portfolio ya tenían una paleta propia (papel cálido, grafito y un acento coral), y la ventana no la seguía.

## Opciones consideradas

1. **Seguir con los componentes del sistema y solo ajustar espacios.** Es lo más barato y se adapta solo al modo oscuro, pero la ventana sigue sin personalidad.
2. **Paleta propia sobre componentes del sistema** (colorear la `List`). La `List` de macOS impone separadores, márgenes y fondo, así que no se consigue el aspecto de tarjetas.
3. **Página propia con `ScrollView`:** fondo cálido, tarjetas blancas, título "Historial" y buscador fijos arriba, y un color para cada modo (claro y oscuro).

## Decisión

Opción 3. La ventana es una única página que se desplaza. Las cifras van en una tarjeta con una curva de la latencia de los últimos 30 dictados. El historial va en una tarjeta por día y muestra el icono real de la app donde se pegó el texto. El buscador está dentro del contenido (⌘F lo enfoca y Esc lo vacía). La paleta vive en `Theme.swift`.

## Por qué

- **Coherencia:** la ventana, el icono y la píldora usan la misma paleta, con el coral reservado para "grabando" y el último punto de la curva.
- **Información, no decoración.** Cada elemento nuevo aporta datos: la curva enseña si la latencia empeora, el icono de la app permite encontrar un dictado de un vistazo y el estado cambia en directo ("Escuchando…", "Transcribiendo…").
- **Se puede comprobar:** `--render-assets` captura la ventana real en claro y en oscuro (`main-window-mockup.png`, `main-window-dark-mockup.png`), así que cada cambio visual se revisa sin depender de capturas de pantalla.

## Consecuencias

- Se pierden cosas que la `List` daba gratis: selección con teclado y la gestión eficiente de miles de filas. Con un tope de 500 dictados en pantalla y `LazyVStack`, no se nota.
- Los colores de modo oscuro se mantienen a mano, en `Theme.swift`.
- La imagen simplificada `history.png` desaparece: la captura de la ventana real la sustituye.
