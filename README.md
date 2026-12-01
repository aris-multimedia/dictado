# Dictado

![Dictado: la píldora en modo manos libres mientras se dicta una instrucción a un agente](docs/portfolio/img/hero.png)

Dictado por voz para Mac: mantienes pulsada una tecla, hablas y el texto aparece escrito en la app que tengas delante. Todo en local, sin internet y gratis.

**Web:** [dictado-mac.vercel.app](https://dictado-mac.vercel.app), con descarga, guía de instalación y una demo que se puede probar en el navegador.

**Estado**: v0.1, en uso diario por su autor. Funciona el flujo completo (atajo → grabación → transcripción → pegado → historial) y está validado con voz real. [Descargar la última versión](https://github.com/aris-multimedia/dictado/releases/latest).

## Problema

Dicto a diario para hablar con Claude Code y escribir mensajes. La herramienta que usaba, Wispr Flow, funciona muy bien pero es de pago y envía el audio a la nube. Quería lo mismo con tres condiciones:

- **Rápido**: que el texto aparezca en torno a 1 s después de terminar de hablar.
- **Privado**: que el audio no salga del Mac.
- **Gratis**: sin suscripción ni licencias de pago.

Y que entienda cómo hablo: castellano, catalán e inglés mezclados en la misma frase.

## Cómo se usa

| Gesto | Qué hace |
|---|---|
| Mantener **⌥ derecho** | Dicta mientras lo mantienes; al soltar, pega el texto |
| **⌥ derecho + Espacio** | Modo manos libres: graba hasta que vuelvas a pulsar ⌥ derecho |
| **Esc** | Descarta la grabación |
| Abrir **Dictado** (Finder, Spotlight o el menú ▸ *Abrir Dictado*) | Ventana con menú lateral: **Dictados** (estado, cifras e historial con buscador), **Cómo funciona**, **Ajustes** (tema claro u oscuro, abrir al iniciar sesión, permisos, borrar historial) y **Acerca de** |
| **⌘,** con la ventana abierta | Ajustes |

El texto se pega en la app activa y queda también en el portapapeles. Dictado vive en la barra de menús (icono de onda); mientras su ventana está abierta aparece también en el Dock.

![Los cuatro estados de la píldora](docs/portfolio/img/pill-states.png)

## Instalación

Ver la [guía de instalación](docs/instalacion.md). Requiere un Mac con Apple Silicon y macOS 14 o posterior. La primera vez descarga el modelo (632 MB) y lo prepara para el Neural Engine (unos 2 minutos).

## Demo

Un dictado real, sin cortes: se mantiene ⌥ derecho, se habla, aparece la píldora, el texto se pega en TextEdit y queda en el historial (713 ms desde que se suelta la tecla).

![Dictado en funcionamiento: grabación, transcripción, pegado e historial](docs/portfolio/img/demo.gif)

Vídeo completo (75 s, también recorre las secciones de la app y el modo oscuro): [docs/portfolio/video/demo.mp4](docs/portfolio/video/demo.mp4).

## Arquitectura

```mermaid
flowchart LR
    K[Teclado<br/>CGEventTap] -->|eventos| SM[HotkeyStateMachine<br/>DictadoCore]
    SM -->|empezar / terminar| R[AudioRecorder<br/>AVAudioEngine → 16 kHz mono]
    R -->|muestras| G{AudioGate<br/>¿hay voz?}
    G -->|sí| W[Transcriber<br/>WhisperKit · Neural Engine]
    W --> C[TranscriptCleaner]
    C --> P[Paster<br/>portapapeles + ⌘V]
    C --> H[(HistoryStore<br/>SQLite local)]
    SM -.estado.-> UI[Píldora flotante<br/>NSPanel]
```

| Pieza | Qué hace | Por qué así |
|---|---|---|
| `HotkeyMonitor` | Escucha el teclado de todo el sistema con un *event tap* de Quartz | Es la única forma de distinguir ⌥ derecho de ⌥ izquierdo y de "tragarse" ⌥+Espacio para que no escriba un espacio raro |
| `HotkeyStateMachine` | Decide si una pulsación es dictado, manos libres o una combinación de teclas | En teclado español ⌥+2 escribe "@": la pulsación es *provisional* durante 300 ms. El audio empieza a grabarse igualmente para no perder la primera palabra |
| `AudioRecorder` | Captura el micro y lo convierte a 16 kHz mono al vuelo | Es el formato que espera Whisper; un motor de audio nuevo por grabación evita problemas al cambiar de micro (AirPods) |
| `AudioGate` | Descarta toques accidentales y silencios | Whisper "alucina" frases de subtítulos ("Gracias por ver el vídeo") cuando recibe silencio |
| `Transcriber` | WhisperKit con Whisper large-v3 turbo | El más rápido en el [benchmark](docs/benchmark.md): ~620 ms con el modelo en memoria |
| `TranscriptCleaner` | Quita etiquetas (`[BLANK_AUDIO]`) y alucinaciones conocidas | Sin borrar frases cortas reales como "Gracias" |
| `Paster` | Portapapeles + simula ⌘V | Funciona en cualquier app, incluida la terminal |
| `HistoryStore` | SQLite del sistema, consultas con parámetros | Cero dependencias; el texto dictado nunca se interpreta como SQL |

El código se divide en dos módulos: **DictadoCore** (lógica pura, sin AppKit, con tests) y **Dictado** (la app de macOS).

## Decisiones clave

| ADR | Decisión | Alternativas descartadas |
|---|---|---|
| [0001](docs/decisiones/0001-transcripcion-local.md) | Transcribir en local | Groq (el audio sale del equipo), dictado de Apple |
| [0002](docs/decisiones/0002-app-nativa-swift-macos.md) | App nativa en Swift, solo Mac | Tauri, fork de Handy, Electron, Python, Hammerspoon |
| [0003](docs/decisiones/0003-alcance-v1.md) | Alcance v1: dictado + historial | Modos por app, limpieza con LLM, diccionario |
| [0004](docs/decisiones/0004-motor-whisperkit.md) | WhisperKit con modelo turbo de 632 MB | whisper.cpp, modelo de 1,6 GB, idioma fijado |
| [0005](docs/decisiones/0005-construccion-y-distribucion.md) | Swift Package Manager, SQLite, DMG sin notarizar | Proyecto de Xcode, SwiftData, Mac App Store |
| [0006](docs/decisiones/0006-firma-local-estable.md) | Certificado de firma local para conservar los permisos | Firma *ad hoc*, Apple Developer Program |
| [0007](docs/decisiones/0007-identidad-visual-ventana.md) | Identidad visual propia en la ventana (paleta cálida, tarjetas, curva de latencia) | Componentes estándar del sistema, `List` coloreada |
| [0010](docs/decisiones/0010-identidad-propia-y-controles-nativos.md) | Identidad propia de Dictado (coral del icono, papel cálido, Instrument Serif en titulares) sobre controles nativos de macOS; autor en una línea en Acerca de | Marca de Aris como identidad, todo nativo sin personalidad |
| [0009](docs/decisiones/0009-marca-aris-y-liquid-glass.md) | Menú lateral, modo oscuro y Liquid Glass (la marca de Aris como identidad se sustituyó por la 0010) | Página única con pie, ventana de Ajustes aparte |
| [0011](docs/decisiones/0011-web-del-producto.md) | Web del producto en `site/`: Astro estático en Vercel, descarga leída de GitHub al compilar, sin analítica ni cookies | Next.js, HTML a mano, GitHub Pages, repositorio aparte |
| [0008](docs/decisiones/0008-listas-con-modelo-de-apple.md) | **Descartada:** formatear listas con el modelo local de Apple. Se implementó, se probó y se revirtió: quien lee los dictados suele ser otro modelo, que entiende las comas | Mantenerla con interruptor, reglas y comandos de voz |

## Seguridad y privacidad

- **El audio nunca sale del Mac.** Se transcribe en local y se descarta; no se guarda en disco.
- **El historial es local** (`~/Library/Application Support/Dictado/history.sqlite`), con permisos `600` (solo tu usuario), y se puede borrar entero desde la app.
- **Única conexión a internet:** la descarga del modelo desde Hugging Face la primera vez.
- **Permisos:** micrófono (grabar) y Accesibilidad, llamada "Control de dispositivos y acceso a datos" en las versiones recientes de macOS (atajo global y pegado). La app no usa red, cámara ni archivos del usuario.
- **SQL:** todas las consultas usan sentencias preparadas; hay un test que guarda `'); DROP TABLE…` y comprueba que se almacena como texto.

## Evals y métricas

- **Benchmark de motores**: latencia y WER con 6 frases en 3 idiomas ([docs/benchmark.md](docs/benchmark.md), script en [bench/](bench/)).
- **Latencia real**: cada dictado guarda su latencia (fin de la grabación → texto listo). La ventana de historial muestra la mediana y el p90.
- **Tests**: 22 tests unitarios de la máquina de estados del atajo, el historial y la limpieza del texto (`swift test`), en CI con GitHub Actions.

| Métrica | Objetivo | Medido |
|---|---|---|
| Latencia, frase de ~5 s | ≤ 1 s | 620 ms (benchmark, voz sintética) |
| Latencia con voz real, dictados de 10–20 s | — | 0,9–1,2 s (primeros dictados reales) |
| Latencia con voz real, dictado de 35 s | — | 2,0 s |
| WER medio (es/ca/en) | — | 3,2 % (voz sintética) |

## Costes

- **Desarrollo:** 0 €. Xcode, Swift, WhisperKit (MIT), modelo Whisper (MIT), SQLite (dominio público), GitHub.
- **Uso:** 0 €. Todo corre en el Mac.
- **Opcional:** Apple Developer Program (99 $/año) solo para quitar el aviso de "desarrollador no identificado" al instalar.

## Desarrollo

```bash
./scripts/setup-signing.sh # una sola vez: certificado local para que macOS no olvide los permisos (ADR 0006)
swift test                 # tests de DictadoCore
./scripts/build-app.sh     # compila y firma build/Dictado.app
open build/Dictado.app
./scripts/render-assets.sh # regenera las imágenes de docs/portfolio/img y el icono
./scripts/make-dmg.sh      # empaqueta dist/Dictado-<versión>.dmg
```

La web del producto está en [site/](site/) (Astro). Se publica sola en Vercel con cada *push* a `main`:

```bash
cd site
npm ci
npm run dev                # http://localhost:4321
npm run build              # genera site/dist
```

Las imágenes del README se generan desde las vistas reales de la app con datos ficticios (`Dictado --render-assets`), así que siempre reflejan el diseño actual y nunca muestran dictados reales.

## Cómo se construyó con Claude Code

- Diseño conversacional primero: requisitos, alternativas y costes antes de escribir código, con cada decisión registrada en un ADR.
- Benchmark antes de construir: los datos cambiaron dos decisiones tomadas por intuición ([docs/benchmark.md](docs/benchmark.md)).
- Modos de autoverificación para el agente: `--transcribe` prueba la transcripción sin micrófono ni permisos y `--render-assets` dibuja la interfaz sin capturar la pantalla.
- Depuración con datos: el permiso que "no funcionaba" se resolvió leyendo los registros de `tccd` ([ADR 0006](docs/decisiones/0006-firma-local-estable.md)).

Relato completo y material para la página de portfolio en [docs/portfolio/](docs/portfolio/README.md).

## Qué haría con más tiempo

- Transcribir por trozos mientras se habla, para que los dictados largos también tarden ~0,6 s.
- Diccionario propio (términos técnicos, nombres) mediante el prompt inicial de Whisper.
- Modos según la app: prompt estructurado en la terminal, tono de email en Gmail.
- Notarizar la app para quitar el aviso de instalación.
- Versión para Windows (Tauri o contribución a Handy).

## Proyectos parecidos

[Handy](https://github.com/cjpais/Handy) (open source, multiplataforma), Wispr Flow, Superwhisper y VoiceInk. Dictado no pretende competir con ellos: es un proyecto para documentar de principio a fin cómo se diseña, se mide y se entrega una herramienta así.

## Licencia

Código bajo licencia [MIT](LICENSE). Las dependencias, el modelo y la tipografía tienen sus propias licencias: ver [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).
