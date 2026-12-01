# 0002. App nativa para macOS en Swift

- **Fecha**: 2026-11-30
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

La app tiene que capturar un atajo global con una tecla modificadora sola (Option derecho), distinguirla del Option izquierdo, grabar audio, transcribir en local y pegar el texto en la app activa. Tiene que ser rápida (en torno a 1 s tras soltar la tecla), gratuita, sencilla de mantener por una sola persona y fácil de instalar para otras personas con Mac.

Lo ideal habría sido una app multiplataforma, pero se acepta que la v1 sea solo para Mac a cambio de simplicidad.

Restricciones: coste cero, sin licencia de pago de Apple, y el autor no programa en Swift ni en Rust (el código se escribe con Claude Code y el autor tiene que poder explicar la arquitectura).

## Opciones consideradas

1. **Usar [Handy](https://github.com/cjpais/Handy) tal cual**: app open source (MIT), multiplataforma, hecha con Tauri y whisper.cpp. Resuelve el problema sin código, pero no deja ningún proyecto propio que explicar.
2. **Fork de Handy**: hereda la parte multiplataforma y la distribución. Contras: base de código grande y ajena (Rust + React), y la mayor parte del mérito no sería propio.
3. **App propia con Tauri (Rust + web)**: multiplataforma en teoría. Contras: dos lenguajes y, aun así, el atajo con modificador solo, la distinción izquierda/derecha y el pegado exigen código nativo por sistema operativo. En Linux con Wayland, capturar teclas globales y simular pegado está bloqueado por diseño.
4. **App propia nativa en Swift**: un solo lenguaje, acceso directo a `CGEventTap`, `NSPanel`, `AVAudioEngine` y Metal/Neural Engine. Contra: solo Mac.
5. **Electron + whisper**: multiplataforma, pero la app pesa más de 150 MB y arrastra los mismos problemas nativos que Tauri.
6. **Script en Python** (pynput + faster-whisper): rápido de prototipar, pero muy difícil de empaquetar e instalar para otras personas y con problemas de permisos en macOS.
7. **Hammerspoon + script**: el prototipo más rápido, pero no se puede distribuir como producto.

## Decisión

App propia nativa para macOS en Swift (opción 4), como app de barra de menús.

## Por qué

- **Lo difícil es nativo.** El atajo con Option derecho, consumir el evento de Option+Espacio para que no escriba un espacio, la píldora flotante que no roba el foco y el pegado con Cmd+V son APIs de macOS. Con cualquier opción multiplataforma habría que escribir ese código igualmente.
- **Latencia.** Swift llama directamente a la GPU y al Neural Engine del Mac, que es lo que decide si el texto aparece en 1 s o en 3.
- **Simplicidad.** Un lenguaje, un binario de pocos MB y pocas piezas que explicar.
- **Coste cero.** Xcode y Swift son gratuitos; para desarrollar y usar la app basta un Apple ID normal.
- **Por qué no Handy.** Existe y es buena. Este proyecto no compite con ella: es un proyecto de portfolio para demostrar el proceso (requisitos, decisiones, medición de latencia, empaquetado y documentación), con una latencia ajustada a Apple Silicon y un historial de dictados como funcionalidades propias.

## Consecuencias

- No habrá versión para Windows ni Linux sin reescribir la interfaz y la integración con el sistema. Si la multiplataforma pasa a ser prioritaria, el camino es Tauri (opción 3) o contribuir a Handy (opción 2).
- La lógica que no depende de macOS (máquina de estados del atajo, historial, normalización de texto) va en un módulo separado y con tests, para que la parte reescribible sea lo más pequeña posible.
- Sin el Apple Developer Program (99 $/año) la app no va notarizada: quien la instale verá el aviso de "desarrollador no identificado" y tendrá que pulsar *Abrir igualmente* una vez. Se documenta en la guía de instalación.
- No se puede publicar en la Mac App Store: el sandbox de la tienda impide pegar en otras apps.
