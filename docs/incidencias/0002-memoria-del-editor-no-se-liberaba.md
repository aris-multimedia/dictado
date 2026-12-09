# 0002. La memoria del editor con IA no se liberaba

- **Fecha**: 2026-12-09
- **Versión afectada**: 0.2.0 y 0.2.1 (desde que existe la limpieza con IA)
- **Corregido en**: 0.2.2
- **Gravedad**: media. Todo funcionaba, pero Dictado se quedaba con unos 2,5 GB de memoria hasta que se cerraba la app. Justo lo que el interruptor de la limpieza con IA prometía evitar.

## Síntoma

El autor apagó la limpieza con IA desde el interruptor para recuperar memoria. En el Monitor de Actividad, Dictado siguió ocupando 2,51 GB, lo mismo que con la limpieza encendida. Esperar unos minutos tampoco cambiaba nada.

La app, la web y el ADR 0013 decían que, al apagarla, la memoria se liberaba al momento, y si no, a los 2 minutos sin dictar.

## Diagnóstico

No se cambió nada hasta tener la causa.

1. **¿Se mira en el sitio correcto?** Sí. La columna *Memoria* del Monitor de Actividad es la huella física del proceso (*physical footprint*), la memoria que de verdad ocupa.
2. **¿Qué es esa memoria?** Con `footprint` sobre el proceso en marcha:

   | Categoría | Memoria |
   |---|---|
   | IOAccelerator (graphics): búferes Metal de la GPU | **2.385 MB** |
   | Memoria normal de la app (malloc) | ~130 MB |
   | Neural Engine (Whisper) | 409 MB, que macOS no cuenta en la huella |
   | Pico de la sesión | 3,6 GB |

   Casi todo era memoria de GPU, y en Dictado la GPU solo la usa el editor (Qwen3.5 4B con MLX). Whisper va en el Neural Engine.
3. **¿Llega a ejecutarse la orden de soltar el modelo?** Sí. El interruptor llama a `MLXEditor.release()`, que borra la referencia al modelo (`container = nil`). La descarga a los 2 minutos sin dictar hace lo mismo.
4. **Entonces, ¿dónde se queda la memoria?** Había dos hipótesis: algo seguía sujetando el modelo, o MLX se quedaba la memoria al soltarlo. Para separarlas se añadió una prueba, `Dictado --editor-memory`, que carga el modelo, edita una frase, lo suelta y mide la huella del proceso junto con los contadores de MLX:

   | Paso | Huella | MLX activa | Reserva de MLX |
   |---|---|---|---|
   | Inicio | 15 MB | 0 MB | 0 MB |
   | Después de una edición | 2.586 MB | 2.257 MB | 120 MB |
   | Después de soltar el modelo | **2.495 MB** | **0 MB** | **2.378 MB** |

   La memoria activa bajaba a cero, así que nada sujetaba el modelo. Los 2,4 GB pasaban enteros a la reserva de MLX.

## Causa raíz

**MLX no devuelve a macOS la memoria de GPU que deja de usar.** Cuando un búfer se libera, lo guarda en una reserva propia para reutilizarlo en el siguiente cálculo. Para un modelo que hace muchas operaciones seguidas eso es rápido. Pero significa que soltar el modelo libera los pesos *dentro* de MLX, no en el sistema. La documentación de MLX lo explica: la memoria solo vuelve a macOS si se vacía la reserva con `Memory.clearCache()` o si se le pone un límite con `Memory.cacheLimit`.

Dictado no hacía ninguna de las dos cosas. Soltar el modelo pasaba los ~2,4 GB de pesos a la reserva, donde se quedaban hasta cerrar la app. Además, esa memoria está marcada como en uso, así que macOS no la puede recuperar cuando la necesita otra app: como mucho la comprime o la manda a swap.

## Arreglo (0.2.2)

### Primer intento: vaciar la reserva

Lo obvio era llamar a `Memory.clearCache()` justo después de soltar el modelo. En la primera medición funcionó: de 2.495 MB a 120 MB. Al repetirla con la app ya empaquetada, falló: después de soltar el modelo volvían a quedar 2.331 MB en la reserva.

`clearCache()` vacía la reserva *en ese instante*. Pero la última referencia a los pesos no siempre desaparece en el momento de soltar el modelo: a veces lo hace un instante después, cuando termina una tarea en segundo plano de la librería. Si esa tarea acaba después de vaciar la reserva, los 2,3 GB llegan a una reserva ya vacía y se quedan ahí. Era una carrera, y una sola medición la había escondido.

### Arreglo final: límite 0 mientras el modelo no está cargado

En [`MLXEditor.swift`](../../Sources/Dictado/MLXEditor.swift):

1. **Al soltar el modelo**, ya sea al apagar el interruptor o en la descarga automática a los 2 minutos, se pone a 0 el límite de la reserva de MLX y se vacía. MLX aplica ese límite cada vez que libera un búfer, así que todo lo que se libere después, aunque llegue tarde, vuelve directamente a macOS. Así lo hace el asignador de memoria de MLX (`MetalAllocator::free`): solo guarda un búfer si la reserva está por debajo del límite.
2. **Al volver a cargar el modelo** se restaura el límite original de MLX, y el editor reutiliza memoria como antes mientras se dicta.
3. **Registro:** cada vez que se suelta el modelo, la app anota cuánta memoria había en la reserva y cuánta queda. Para verlo:

   ```bash
   log stream --predicate 'subsystem == "dev.dictado.mac" AND category == "editor"' --level info
   ```

Mientras se dicta no se cambia nada. Un límite fijo habría afectado al rendimiento del editor, y lo que fallaba era soltar la memoria, no usarla.

## Verificación

Después de la carrera, la prueba `Dictado --editor-memory` pasó a hacer tres rondas de cargar, editar y soltar. Se lanzó dos veces con la app empaquetada, es decir, seis liberaciones:

| Paso | Huella | MLX activa | Reserva de MLX |
|---|---|---|---|
| Después de una edición | 2.557–2.649 MB | 2.257 MB | 120–122 MB |
| Después de soltar el modelo | **83–211 MB** | 0 MB | **0 MB** |

- En las seis, la reserva queda en 0 MB y la huella baja de ~2,6 GB a menos de 220 MB.
- En las rondas 2 y 3 la reserva vuelve a usarse mientras se edita (~120 MB): al recargar el modelo, el límite se restaura.
- 94 tests en verde y análisis estático (Snyk Code) sin incidencias.

## Lecciones

- **"Liberar" en el código no es liberar en el sistema.** Borrar la referencia al modelo era correcto, pero la librería de debajo tiene su propia reserva. La comprobación que vale es la del Monitor de Actividad, no la del código.
- **Una medición buena no prueba un arreglo.** El primer intento pasó la prueba una vez y falló la siguiente. Repetir la prueba, y hacerla repetitiva, destapó la carrera.
- **Medir separa las hipótesis.** La huella sola encajaba con las dos explicaciones. Con los contadores de MLX se vio cuál era la buena.
- **Una promesa en la interfaz es un requisito.** El interruptor existía para recuperar memoria. Ahora hay una prueba repetible que demuestra que lo hace.
