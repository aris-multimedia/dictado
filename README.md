# Dictado

![Dictado: la píldora en modo manos libres mientras se dicta una instrucción a un agente](docs/portfolio/img/hero.png)

Dictado por voz para Mac: mantienes pulsada una tecla, hablas y el texto aparece escrito en la app que tengas delante. Todo en local, sin internet y gratis.

**Web:** [dictado-mac.vercel.app](https://dictado-mac.vercel.app), con descarga, guía de instalación y una demo que se puede probar en el navegador.

**Estado**: v0.2.2, en uso diario por su autor. Transcribe mientras hablas (en torno a 1 s al soltar, dure el dictado 10 segundos o 5 minutos), separa en párrafos y, opcionalmente, limpia el texto con una IA local. [Descargar la última versión](https://github.com/aris-multimedia/dictado/releases/latest).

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
| Abrir **Dictado** (Finder, Spotlight o el menú ▸ *Abrir Dictado*) | Ventana con menú lateral: **Dictados** (estado, cifras e historial con buscador), **Cómo funciona**, **Ajustes** (tema claro u oscuro, abrir al iniciar sesión, separar en párrafos, permisos, borrar historial) y **Acerca de** |
| **⌘,** con la ventana abierta | Ajustes |

El texto se pega en la app activa y queda también en el portapapeles. Los dictados largos se transcriben mientras hablas, así que al soltar la tecla el texto tarda lo mismo en aparecer dure 10 segundos o 5 minutos, y llega separado en párrafos según tus pausas (se puede desactivar en Ajustes).

Con la **limpieza con IA** (opcional: se descarga, se activa y se desactiva en Ajustes o desde el menú de la barra superior), un segundo modelo local (Qwen3.5 4B) quita las muletillas ("o sea", "¿vale?"), las correcciones sobre la marcha ("el martes, ah no, el miércoles" → "el miércoles") y pone las enumeraciones en lista. **Nunca añade palabras**: el código comprueba cada edición antes de pegarla, y si el modelo intenta cambiar o inventar algo, se restaura lo que dijiste. El historial guarda las dos versiones.

Dictado vive en la barra de menús (icono de onda); mientras su ventana está abierta aparece también en el Dock.

![Los cuatro estados de la píldora](docs/portfolio/img/pill-states.png)

## Instalación

Ver la [guía de instalación](docs/instalacion.md). Requiere un Mac con Apple Silicon y macOS 14 o posterior. La primera vez descarga el modelo de voz (632 MB) y lo prepara para el Neural Engine (unos 2 minutos). La limpieza con IA es opcional: su modelo (3 GB) se descarga desde Ajustes.

## Demo

Se mantiene ⌥ derecho, se habla, aparece la píldora y, al soltar, el texto se pega ya limpio, con la enumeración convertida en lista.

![Dictado en funcionamiento: la píldora mientras se habla y el texto pegado con una lista](docs/portfolio/img/demo.gif)

Vídeo completo (32 s): dos dictados, el historial, los ajustes y Acerca de, en modo oscuro: [docs/portfolio/video/demo.mp4](docs/portfolio/video/demo.mp4). El vídeo y el GIF se generan fotograma a fotograma con las vistas reales de la app y datos de ejemplo (`./scripts/render-film.sh`); no es una grabación de pantalla, y cualquiera puede regenerarlo con un comando.

## Arquitectura

```mermaid
flowchart LR
    K[Teclado<br/>CGEventTap] -->|eventos| SM[HotkeyStateMachine<br/>DictadoCore]
    SM -->|empezar / terminar| R[AudioRecorder<br/>AVAudioEngine → 16 kHz mono]
    R -->|bloques de audio,<br/>mientras se habla| S[SpeechSegmenter<br/>corta en las pausas]
    S -->|trozo terminado| G{AudioGate<br/>¿hay voz?}
    G -->|sí| W[Transcriber<br/>WhisperKit · Neural Engine]
    W --> C[TranscriptCleaner]
    C --> A[TranscriptAssembler<br/>une trozos y párrafos]
    C -->|trozo transcrito| E[MLXEditor<br/>Qwen3.5 4B · GPU]
    E --> V{EditGuard<br/>¿solo palabras dictadas?}
    V -->|sí / reparada| A
    A --> P[Paster<br/>portapapeles + ⌘V]
    A --> H[(HistoryStore<br/>SQLite local)]
    SM -.estado.-> UI[Píldora flotante<br/>NSPanel]
```

| Pieza | Qué hace | Por qué así |
|---|---|---|
| `HotkeyMonitor` | Escucha el teclado de todo el sistema con un *event tap* de Quartz | Es la única forma de distinguir ⌥ derecho de ⌥ izquierdo y de "tragarse" ⌥+Espacio para que no escriba un espacio raro |
| `HotkeyStateMachine` | Decide si una pulsación es dictado, manos libres o una combinación de teclas | En teclado español ⌥+2 escribe "@": la pulsación es *provisional* durante 300 ms. El audio empieza a grabarse igualmente para no perder la primera palabra |
| `AudioRecorder` | Captura el micro y lo convierte a 16 kHz mono al vuelo | Es el formato que espera Whisper; un motor de audio nuevo por grabación evita problemas al cambiar de micro (AirPods) |
| `SpeechSegmenter` | Corta el audio en trozos en las pausas naturales, mientras se graba | Cada trozo se transcribe en segundo plano mientras sigues hablando; al soltar solo queda el último ([ADR 0012](docs/decisiones/0012-transcripcion-mientras-se-habla.md)). Trozos contiguos: nunca se pierde audio |
| `DictationStream` | Cola que transcribe los trozos en orden mientras se graba | Whisper va ~50 veces más rápido que el habla, así que nunca se queda atrás |
| `TranscriptAssembler` | Une los trozos: párrafo tras una pausa larga al final de una frase, espacio en el resto | Repara las marcas de un corte a mitad de frase ("con Apple. que" → "con Apple, que") |
| `MLXEditor` | Limpia y da formato a cada trozo con Qwen3.5 4B en la GPU, mientras Whisper usa el Neural Engine | El mejor de 5 modelos comparados en la [batería de pruebas](docs/benchmark.md#editor-con-ia-comparación-de-modelos-2026-12-02); se carga al dictar y se libera tras 2 min sin dictar o al desactivarlo, vaciando también la reserva de memoria de MLX ([ADR 0013](docs/decisiones/0013-editor-de-texto-con-ia.md), [incidencia 0002](docs/incidencias/0002-memoria-del-editor-no-se-liberaba.md)) |
| `EditVerifier` · `EditRepair` · `EditGuard` | Comprueban que la edición solo borra palabras y cambia el formato; si cambia o añade alguna, la restauran | Que el modelo *no pueda* inventar, en lugar de esperar que no lo haga |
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
| [0012](docs/decisiones/0012-transcripcion-mientras-se-habla.md) | Transcribir mientras se habla (segmentador propio por pausas + cola) y párrafos por las pausas, sin contexto entre trozos | Transcribir todo al soltar, `AudioStreamTranscriber` de WhisperKit, pasar el texto anterior como contexto (traducía al cambiar de idioma) |
| [0013](docs/decisiones/0013-editor-de-texto-con-ia.md) | Editor con IA local (Qwen3.5 4B con MLX) que quita muletillas y correcciones y da formato; verificación y reparación en código para que nunca añada palabras | Modelo de Apple (traduce el catalán, se inventa listas), Qwen3-4B, Gemma 4, Qwen3.5-2B, reescritura libre, modelo en la nube |
| [0014](docs/decisiones/0014-revision-web-con-impeccable.md) | Revisión de la web con Impeccable: corregir datos, fallos, accesibilidad y móvil; latencia contada como «en torno a 1 s» | Rediseñar la identidad visual en el mismo cambio (aplazado), dejar las cifras hasta el rediseño |
| [0011](docs/decisiones/0011-web-del-producto.md) | Web del producto en `site/`: Astro estático en Vercel, descarga leída de GitHub al compilar, sin analítica ni cookies | Next.js, HTML a mano, GitHub Pages, repositorio aparte |
| [0008](docs/decisiones/0008-listas-con-modelo-de-apple.md) | **Descartada:** formatear listas con el modelo local de Apple. Se implementó, se probó y se revirtió: quien lee los dictados suele ser otro modelo, que entiende las comas | Mantenerla con interruptor, reglas y comandos de voz |

### Incidencias

Fallos encontrados en el uso real, con su diagnóstico y su arreglo:

| # | Qué pasaba | Causa | Corregido en |
|---|---|---|---|
| [0001](docs/incidencias/0001-pildora-invisible-tras-reposo.md) | Tras un reposo, la píldora dejaba de verse aunque el dictado funcionaba | macOS renovaba los escritorios (Spaces) al despertar y la ventana, creada una sola vez, se quedaba en los antiguos; la app confiaba en `isVisible` | 0.2.1 |
| [0002](docs/incidencias/0002-memoria-del-editor-no-se-liberaba.md) | Al apagar la limpieza con IA, Dictado seguía ocupando ~2,5 GB hasta cerrar la app | Al soltar el modelo, MLX guardaba sus 2,4 GB de memoria de GPU en una reserva propia y no los devolvía a macOS | 0.2.2 |

## Seguridad y privacidad

- **El audio nunca sale del Mac.** Se transcribe en local y se descarta; no se guarda en disco.
- **El historial es local** (`~/Library/Application Support/Dictado/history.sqlite`), con permisos `600` (solo tu usuario), y se puede borrar entero desde la app.
- **Únicas conexiones a internet:** la descarga de los modelos desde Hugging Face, la primera vez. El de la limpieza con IA solo si se pide en Ajustes. Después se cargan del disco, sin red.
- **La IA no puede inventar:** cada edición del modelo pasa por `EditVerifier` antes de pegarse; si añade o cambia palabras, `EditRepair` las restaura. Probado con casos en los que el modelo tradujo o inventó frases.
- **Permisos:** micrófono (grabar) y Accesibilidad, llamada "Control de dispositivos y acceso a datos" en las versiones recientes de macOS (atajo global y pegado). La app no usa red, cámara ni archivos del usuario.
- **SQL:** todas las consultas usan sentencias preparadas; hay un test que guarda `'); DROP TABLE…` y comprueba que se almacena como texto.

## Evals y métricas

- **Benchmark de motores**: latencia y WER con 6 frases en 3 idiomas ([docs/benchmark.md](docs/benchmark.md), script en [bench/](bench/)).
- **Latencia real**: cada dictado guarda su latencia (fin de la grabación → texto listo). La ventana de historial muestra la mediana y el p90.
- **Dictados largos**: espera y WER de 48 s a 5 min 31 s en tres idiomas, antes y después de transcribir mientras se habla ([docs/benchmark.md](docs/benchmark.md#dictados-largos-transcribir-mientras-se-habla-2026-12-02)).
- **Editor con IA**: 30 casos con su resultado esperado y 5 modelos comparados, puntuados por el mismo verificador ([docs/benchmark.md](docs/benchmark.md#editor-con-ia-comparación-de-modelos-2026-12-02), casos en [bench/editor/](bench/editor/)).
- **Tests**: 69 tests unitarios de la máquina de estados del atajo, el historial, la limpieza del texto, el segmentador de pausas, la unión de trozos y la verificación y reparación de las ediciones (`swift test`), en CI con GitHub Actions.

| Métrica | Objetivo | Medido |
|---|---|---|
| Latencia, frase de ~5 s | ≤ 1 s | 620 ms (benchmark, voz sintética) |
| Latencia con voz real, dictados de 10–20 s | — | 0,9–1,2 s (primeros dictados reales) |
| Latencia con voz real, dictado de 35 s (antes de la ADR 0012) | — | 2,0 s |
| Latencia, dictado de 4,5 min (voz real, antes de la ADR 0012) | — | 10–12,5 s |
| Latencia, dictado de 5,5 min (voz sintética, transcribiendo mientras se habla) | ≤ 2 s | 1,2 s (antes: 16,5 s) |
| Latencia con limpieza con IA, dictado de 24–48 s (voz sintética) | ≤ 2,5 s | 1,9–2,1 s |
| Ediciones de la IA que solo contienen palabras dictadas (tras verificar y reparar) | 100 % | 100 % (30/30) |
| WER medio (es/ca/en) | — | 3,2 % (voz sintética) |

## Costes

- **Desarrollo:** 0 €. Xcode, Swift, WhisperKit (MIT), modelo Whisper (MIT), MLX (MIT), Qwen3.5 (Apache 2.0), SQLite (dominio público), GitHub.
- **Uso:** 0 €. Todo corre en el Mac. La limpieza con IA, si se activa, ocupa 3 GB en disco y ~3,6 GB de memoria mientras está cargada (se libera a los 2 minutos sin dictar o al desactivarla).

## Cuánto tarda

- **Sin limpieza con IA:** en torno a 1 s al soltar la tecla (0,9–1,5 s medidos), dure el dictado 10 segundos o 5 minutos, porque los trozos se transcriben mientras se habla. Las frases cortas, en menos de un segundo. Si hablas sin pausas, Dictado corta igualmente cada 12–16 s.
- **Con limpieza con IA:** unos 2–3 s en total en los dictados largos. El último trozo se transcribe y se edita, y una pasada final lee el texto entero para decidir dónde van los párrafos. Los dictados de menos de 6 palabras no se editan.
- **La primera vez:** unos 2 minutos para preparar el modelo de voz. Al editor le cuesta 1–2 s cargarse si llevaba más de 2 minutos sin usarse, y ese tiempo se solapa con el habla.
- **Opcional:** Apple Developer Program (99 $/año) solo para quitar el aviso de "desarrollador no identificado" al instalar.

## Desarrollo

```bash
./scripts/setup-signing.sh # una sola vez: certificado local para que macOS no olvide los permisos (ADR 0006)
xcodebuild -downloadComponent MetalToolchain   # una vez: MLX compila shaders de Metal
swift test                 # tests de DictadoCore
./scripts/build-app.sh     # compila y firma build/Dictado.app
open build/Dictado.app
./scripts/render-assets.sh # regenera las imágenes de docs/portfolio/img y el icono
./scripts/render-film.sh   # regenera el vídeo de la web y el GIF del README
./scripts/make-dmg.sh      # empaqueta dist/Dictado-<versión>.dmg
```

Si la píldora no aparece, [scripts/diagnostics/](scripts/diagnostics/) tiene dos herramientas que leen el estado de su ventana sin capturar la pantalla ([incidencia 0001](docs/incidencias/0001-pildora-invisible-tras-reposo.md)).

Para comprobar que el editor con IA devuelve la memoria al soltarse ([incidencia 0002](docs/incidencias/0002-memoria-del-editor-no-se-liberaba.md)):

```bash
"$(swift build -c release --show-bin-path)/Dictado" --editor-memory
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

- Palabras clave propias (nombres, términos técnicos) que Whisper oye mal, aprendidas al corregir un dictado.
- Notarizar la app para quitar el aviso de instalación.
- Versión para Windows (Tauri o contribución a Handy).

## Proyectos parecidos

[Handy](https://github.com/cjpais/Handy) (open source, multiplataforma), Wispr Flow, Superwhisper y VoiceInk. Dictado no pretende competir con ellos: es un proyecto para documentar de principio a fin cómo se diseña, se mide y se entrega una herramienta así.

## Licencia

Código bajo licencia [MIT](LICENSE). Las dependencias, el modelo y la tipografía tienen sus propias licencias: ver [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).
