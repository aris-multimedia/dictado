# 0010. Dictado como producto: identidad propia y controles nativos

- **Fecha**: 2026-11-30
- **Estado**: Aceptada (sustituye en parte a la [ADR 0009](0009-marca-aris-y-liquid-glass.md))
- **Proyecto**: Dictado por voz

## Contexto

La ADR 0009 vistió la app con la marca de Aris Multimedia: los colores y las tipografías Syne y Geist de la web, un bloque oscuro "Desarrollado por" y la firma fija en el menú lateral. Al verla, el usuario reorientó el encargo:
- tratarla como un producto para cualquier usuario, no como una herramienta personal;
- el autor, solo como una mención pequeña con su nombre y su logo;
- identidad propia de la app (iconos, colores, estilo), pero con controles nativos, para que se reconozca como una app de Mac;
- Wispr Flow como referencia.

La referencia es Wispr Flow para Mac: fondo cálido, titulares con una serif con carácter, menú lateral y controles del sistema.

## Opciones consideradas

1. **Seguir con la marca de Aris.** Es coherente con la web del autor, pero la app parece una pieza de su portfolio y no un producto. Además, las tipografías de la web chocan con los controles del sistema.
2. **Todo nativo, sin identidad** (San Francisco, gris del sistema, acento azul). Parece de Mac, pero es una app más sin personalidad, que era el punto de partida de la ADR 0007.
3. **Identidad propia de Dictado sobre controles nativos.** El color, el icono y la tipografía de los titulares son de Dictado. Todo lo demás es del sistema: `Form` agrupado, `Toggle`, `Picker`, botones, el buscador `.searchable` y los menús.

## Decisión

Opción 3:
- **Color:** el coral del icono, `#EE5A3B`, aplicado con `.tint()` a todos los controles nativos y a los iconos del menú lateral. Fondo de papel cálido, con su versión de grafito cálido para el modo oscuro.
- **Tipografía:** *Instrument Serif* (licencia OFL) solo en los títulos de página y en el nombre de la app. El resto, San Francisco.
- **Controles:** selector segmentado, interruptor y botones del sistema, y búsqueda nativa en la barra de la ventana (⌘F). "Acerca de" sigue el estilo clásico de Mac: icono, nombre, versión y botones del sistema.
- **Ajustes, en las tarjetas de la app.** Primero se probó el `Form` agrupado nativo, pero sus tarjetas tienen otro fondo, otro borde y otro margen, y la página se veía distinta del resto (lo notó el usuario). Se dejaron los controles nativos dentro de las mismas tarjetas que el historial.
- **Autor:** una sola línea pequeña al final de "Acerca de": el logo diminuto, "Creado por Adrià León Aris · arismultimedia.com" y el enlace. Se quita del menú lateral y del menú Ayuda.
- **Pie del menú lateral:** el estado de la app ("Listo · todo en tu Mac"), que es información útil para el usuario.

## Por qué

- **Producto antes que portfolio.** Quien instale Dictado debe ver una app, no un currículum. La autoría queda para quien la busque.
- **Se nota que es de Mac:** los controles se comportan, se leen y se adaptan (accesibilidad, modo oscuro, Liquid Glass) como el usuario espera, sin reimplementarlos.
- **Y aun así es reconocible:** el coral del icono se repite en los controles, la serif da carácter a los titulares y el fondo cálido la distingue del gris del sistema.

## Consecuencias

- Se eliminan Syne y Geist y se incluye Instrument Serif, de unos 70 KB.
- El logo de Aris sigue en la app, pero solo en la línea de créditos.
- **Lección para la entrevista:** el primer rediseño respondía a la petición literal (la firma y la estética de la web del autor), no a para qué servía la app. Ver el resultado aclaró la necesidad real: un producto con identidad propia.
