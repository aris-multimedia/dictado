# 0005. Construcción con Swift Package Manager y distribución sin notarizar

- **Fecha**: 2026-11-30
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

Hay que compilar, testear y empaquetar la app de forma reproducible desde la terminal (Claude Code y CI) y que cualquiera con Mac pueda instalarla. Restricción: sin pagar el Apple Developer Program (99 $/año).

## Opciones consideradas

**Proyecto**
1. **Proyecto de Xcode (`.xcodeproj`)**: lo estándar, pero es un fichero enorme y difícil de revisar en un diff, y está pensado para usarse desde la interfaz de Xcode.
2. **XcodeGen o Tuist**: generan el proyecto desde un YAML. Añaden una herramienta más.
3. **Swift Package Manager + script de empaquetado**: `Package.swift` legible, `swift build` y `swift test` desde la terminal y en CI; un script de 30 líneas monta el `.app`.

**Historial**
1. **SwiftData / Core Data**: más abstracción de la necesaria para una tabla.
2. **GRDB u otra librería**: cómoda, pero es una dependencia más.
3. **SQLite del sistema (`import SQLite3`)**: viene con macOS, cero dependencias.

**Distribución**
1. **Mac App Store**: exige el programa de pago, y su sandbox impide pegar en otras apps. Inviable.
2. **DMG firmado con Developer ID y notarizado**: sin avisos al instalar, pero exige el programa de pago.
3. **DMG en GitHub Releases, firmado en local sin notarizar**: gratis; al abrirla la primera vez, macOS pide confirmarlo en *Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente*.

## Decisión

- Swift Package Manager con dos módulos: `DictadoCore` (lógica pura con tests) y `Dictado` (la app de macOS), más `scripts/build-app.sh` y `scripts/make-dmg.sh`.
- Historial con SQLite del sistema.
- Distribución como DMG en GitHub Releases, sin notarizar, con su checksum SHA-256 y una guía de instalación con capturas.

## Por qué

- Todo se construye con un comando (`./scripts/build-app.sh`) y lo mismo corre en CI.
- La lógica difícil (máquina de estados del atajo, historial, limpieza del texto) no depende de AppKit y se testea en milisegundos.
- La única dependencia externa es WhisperKit.
- Coste cero. El aviso de instalación es aceptable para un público técnico si se explica bien.

## Consecuencias

- **Firma durante el desarrollo.** Sin certificado, el script firma *ad hoc* y macOS olvida los permisos (Accesibilidad) en cada recompilación. Con un Apple ID gratuito añadido en Xcode se genera un certificado "Apple Development" y el script lo usa solo, con lo que los permisos se conservan.
- **Si la app tuviera usuarios no técnicos**, el siguiente paso sería pagar el programa y notarizar. El script ya admite `CODESIGN_IDENTITY`.
- El módulo de la app usa el modo de lenguaje Swift 5 (el núcleo usa Swift 6 estricto): el *event tap* es un callback de C y los tipos de WhisperKit no son `Sendable`. Es un compromiso pragmático; se puede revisar más adelante.
