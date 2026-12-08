# 0014. Revisión de la web con Impeccable: corregir datos y fallos, aplazar el rediseño

- **Fecha**: 2026-12-08
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

La web del producto (ADR 0011) llevaba una semana publicada. Se revisó con [Impeccable](https://github.com/pbakaus/impeccable), una skill de diseño para agentes, en dos pasadas independientes:
- una revisión de diseño y UX con las heurísticas de Nielsen (25/36);
- una auditoría técnica con su detector automático y Lighthouse (15/20; Lighthouse dio 100 en las cuatro categorías).

La revisión encontró cinco tipos de problemas:
- **Datos que no cuadraban con el propio repositorio.** La web prometía "menos de 1 s aunque hables 5 minutos", y el benchmark mide 1,2 s a 4× y 1,5 s en tiempo real. El tiempo extra de la limpieza con IA aparecía de tres formas distintas, y la guía pedía Xcode 16 cuando el proyecto necesita Xcode 27.
- **Fallos visuales:**
  - un borde suelto en las rejillas a 960 px o menos;
  - el reloj del vídeo del hero, cortado porque el código le imponía una proporción que no era la del vídeo;
  - líneas de unos 100 caracteres en la guía.
- **Accesibilidad:** el vídeo en bucle no se podía pausar y la demo tenía tres regiones `aria-live`. Además, las frases en catalán e inglés no llevaban `lang`.
- **Uso en el móvil:** el menú desaparecía y "Descargar para Mac" bajaba un .dmg al teléfono.
- **Identidad visual:** papel crema, coral, Instrument Serif y listas de icono con título se parecen al estilo por defecto de las webs hechas con IA.

## Opciones consideradas

1. **Corregir todo, rediseño incluido.** Ataca también la crítica de identidad, pero cambia la paleta que la ADR 0009 decidió para que la web coincidiera con la app. Mezcla además correcciones verificables con decisiones de gusto en un mismo cambio.
2. **Corregir datos, fallos, accesibilidad y móvil, y aplazar el rediseño.** Arregla lo que es objetivamente incorrecto y deja la identidad para una decisión aparte.
3. **No tocar nada hasta el rediseño.** Mantiene publicadas cifras que el propio benchmark contradice.

## Decisión

Opción 2. Se corrigen los datos, los fallos visuales, la accesibilidad y el uso en el móvil, más tres mejoras de contenido:
- una pregunta frecuente que explica en qué se diferencia del dictado que trae macOS;
- frases de ejemplo que no son solo de programador;
- una nota honesta de que la limpieza con IA es prudente con las muletillas.

La latencia se cuenta como "en torno a 1 s al soltar, dure 10 segundos o 5 minutos", y "menos de un segundo" queda solo para frases cortas. En el móvil, el botón de descarga abre el panel de compartir o copia el enlace para abrirlo en el Mac; no hay analítica ni envío a ningún servidor.

## Por qué

- **Una cifra exagerada cuesta más que una cifra modesta.** Cualquiera que abra `docs/benchmark.md` la puede comprobar, y en una entrevista es lo primero que se pregunta.
- **Separar lo verificable de lo opinable.** Los fallos de datos, rejilla y accesibilidad tienen una respuesta correcta. El rediseño es una decisión de marca que merece su propia ADR.
- **El detector lo confirma.** Tras los cambios solo quedan dos avisos: el fondo crema (decisión de marca, aplazada) y los puntos animados de "Transcribiendo", que reproducen fielmente un estado real de la app (falso positivo).

## Consecuencias

- La web y el README dicen lo mismo que el benchmark.
- El rediseño de identidad queda pendiente. Si se hace, sustituirá la parte visual de la ADR 0009 en la web: el estilo propio saldría de la píldora negra, las teclas y la barra de menús, no de la paleta crema y la serif.
- Quedan fuera de este cambio, porque necesitan material o decisiones del autor:
  - capturas del aviso de Gatekeeper y del permiso de Accesibilidad en macOS en español;
  - un canal de soporte además de GitHub;
  - un enlace al caso de estudio desde "Quién está detrás".
