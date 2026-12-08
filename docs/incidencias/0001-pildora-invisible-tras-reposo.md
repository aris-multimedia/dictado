# 0001. La píldora no aparecía después de un reposo

- **Fecha**: 2026-12-08
- **Versión afectada**: 0.1.0 a 0.2.0
- **Corregido en**: 0.2.1
- **Gravedad**: media. El dictado funcionaba, pero sin la píldora no se ve si está grabando, ni se pueden usar sus botones en manos libres.

## Síntoma

El autor usaba la app a diario con el portátil cerrado y dos monitores externos, uno de ellos en vertical. A veces, normalmente después de suspender el Mac, la píldora dejaba de aparecer:
- al mantener ⌥ derecha se encendía el indicador del micrófono de macOS;
- al soltar, el texto se pegaba bien;
- pero la píldora no salía en ninguna de las dos pantallas.

Cerrar la app y volver a abrirla lo arreglaba hasta el siguiente reposo.

## Diagnóstico

No se cambió nada hasta tener la causa. La terminal no tenía permiso de grabación de pantalla, así que todas las pruebas usaron los **metadatos de las ventanas**, sin capturar píxeles.

1. **¿Sigue viva la app?** Sí: proceso en marcha, micrófono activo y texto pegado. El fallo estaba solo en la ventana de la píldora.
2. **¿Dónde está la ventana?** Con `CGWindowListCopyWindowInfo` se veía que la ventana existía y tenía la posición correcta: abajo y en el centro de la pantalla principal. Así se descartó la primera hipótesis, que salía en la otra pantalla, la del ratón.
3. **¿Qué pasa al dictar?** Un registro de 80 ms ([`pill-window-log.swift`](../../scripts/diagnostics/pill-window-log.swift)) captó el momento de soltar la tecla. La app actualizaba la ventana, pero el servidor de ventanas la marcaba todo el tiempo como **fuera de pantalla** (`onscreen=false`).
4. **¿Por qué fuera de pantalla?** Con [`pill-spaces.swift`](../../scripts/diagnostics/pill-spaces.swift) se vio que la ventana pertenecía a tres escritorios (Spaces) de macOS, y a **ninguno de los dos que se estaban viendo**. Al cambiar de escritorio, el registro mostró la ventana deslizándose junto con esos escritorios ajenos (`x = 8512 → 4740 → 770`), siempre fuera de la vista.

## Causa raíz

Se juntaban dos cosas:

- **macOS renueva los escritorios** cuando despierta y vuelve a conectar los monitores. Uno de los escritorios tenía un identificador nuevo. La píldora está configurada para estar en todos los escritorios (`canJoinAllSpaces`), pero quedó asociada a los antiguos.
- **La app creaba la ventana una sola vez y confiaba en su estado.** Solo la volvía a colocar si `panel.isVisible` era falso. Para AppKit seguía siendo visible, porque lo era, solo que en un escritorio que nadie miraba. Así que la app nunca la recolocaba.

Además, había una carrera menor. La píldora se muestra un ciclo después de pedirlo, para que se vea la animación. Si se ocultaba justo en ese intervalo, la tarea pendiente la volvía a marcar como visible y la orden de quitarla de la pantalla se cancelaba.

## Arreglo (0.2.1)

En [`RecordingPanel.swift`](../../Sources/Dictado/RecordingPanel.swift):

1. **Cada dictado nuevo vuelve a colocar la píldora** en la pantalla y el escritorio actuales, sin fiarse de `isVisible`.
2. **Comprobación final:** si después de traerla al frente no está en el escritorio activo (`isOnActiveSpace`), se desecha y se crea una nueva.
3. **Al despertar, cambiar las pantallas o cambiar de escritorio**, si la píldora no se está usando se desecha. El siguiente dictado crea una nueva, que es lo que antes había que hacer reiniciando la app a mano.
4. **Un solo indicador de intención** (`wantsVisible`) para mostrar y ocultar, así que una orden de ocultar ya no se puede deshacer por una tarea pendiente.
5. **Registro:** cada vez que se muestra la píldora, la app anota si está en el escritorio activo y en qué pantalla. Para verlo:

   ```bash
   log stream --predicate 'subsystem == "dev.dictado.mac" AND category == "pill"' --level info
   ```

## Verificación

- 94 tests en verde. La ventana flotante no tiene tests automáticos, porque depende del servidor de ventanas.
- El reposo no se puede provocar desde un script, así que la prueba definitiva es el uso diario. Si vuelve a fallar, primero se mira el registro de la app y después se repiten los dos diagnósticos de arriba.

## Lecciones

- **Separar el síntoma del componente.** "No funciona" era en realidad "dictado bien, ventana mal", y eso acotó la búsqueda desde el principio.
- **Medir sin permisos especiales.** Los metadatos del servidor de ventanas bastaron para ver lo que la pantalla no enseñaba.
- **No confiar en el estado que guarda la app sobre el sistema.** `isVisible` decía la verdad para AppKit y aun así no describía lo que veía el usuario. Una app que vive días en segundo plano tiene que volver a comprobar su sitio en cada uso.
- **Descartar la primera hipótesis con datos.** La idea de que salía en la otra pantalla era razonable y además era un defecto real, pero no era la causa.
