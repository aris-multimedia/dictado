# Licencias de terceros

Dictado incluye o descarga los siguientes componentes.

## WhisperKit (argmax-oss-swift) — MIT

```
MIT License

Copyright (c) 2024 argmax, inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Modelo Whisper large-v3 turbo — MIT

Modelo de OpenAI (https://github.com/openai/whisper), licencia MIT, Copyright (c) 2022 OpenAI. Se usa la conversión a Core ML publicada por Argmax en https://huggingface.co/argmaxinc/whisperkit-coreml. El modelo no va dentro de la app: se descarga la primera vez que se abre.

## Editor con IA (ADR 0013)

**Modelo Qwen3.5-4B (4 bits, `mlx-community/Qwen3.5-4B-4bit`) — Apache License 2.0.** Copyright Alibaba Cloud (equipo Qwen). No va dentro de la app: se descarga de Hugging Face la primera vez que el usuario lo pide en Ajustes. Licencia: https://www.apache.org/licenses/LICENSE-2.0

Bibliotecas incluidas en la app para ejecutarlo:

| Biblioteca | Licencia |
|---|---|
| [mlx-swift](https://github.com/ml-explore/mlx-swift), [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) (Apple) | MIT |
| [swift-transformers](https://github.com/huggingface/swift-transformers), [swift-huggingface](https://github.com/huggingface/swift-huggingface), [swift-jinja](https://github.com/huggingface/swift-jinja) (Hugging Face) | Apache 2.0 |
| [swift-crypto](https://github.com/apple/swift-crypto), [swift-collections](https://github.com/apple/swift-collections), [swift-numerics](https://github.com/apple/swift-numerics), [swift-asn1](https://github.com/apple/swift-asn1) (Apple) | Apache 2.0 |
| [yyjson](https://github.com/ibireme/yyjson), [EventSource](https://github.com/mattt/EventSource) | MIT |
| [swift-syntax](https://github.com/swiftlang/swift-syntax) (solo al compilar, para macros) | Apache 2.0 |

Los textos completos de cada licencia están en sus repositorios.

## SQLite — dominio público

Se usa la biblioteca SQLite incluida en macOS (https://sqlite.org/copyright.html).

## Instrument Serif — SIL Open Font License 1.1

Copyright 2022 The Instrument Serif Project Authors (https://github.com/Instrument/instrument-serif). Incluida en `Resources/Fonts/InstrumentSerif.ttf`; licencia completa en `Resources/Fonts/InstrumentSerif-OFL.txt`.

## Logo de Aris Multimedia

`Resources/ArisLogo.svg` es la marca del autor (Adrià León Aris · arismultimedia.com). No forma parte de la licencia del código.
