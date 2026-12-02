import AVFoundation
import DictadoCore
import Foundation

/// Command-line self test that runs audio files through the same pipeline as
/// the app (Transcriber + TranscriptCleaner), without UI or permissions:
///
///     Dictado.app/Contents/MacOS/Dictado --transcribe a.wav [b.wav ...]
///
/// `--stream` replays each file as if it came from the microphone (100 ms
/// blocks, in real time or `--speed N` times faster) through the streamed
/// pipeline (ADR 0012) and measures the wait after the "key is released":
///
///     Dictado --stream [--speed 4] [--edit] [--context] [--target 12] [--short-pause 0.45] [--no-paragraphs] a.wav ...
///
/// `--edit` adds the AI editor (ADR 0013), as in the app when it is on.
enum SelfTest {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        if args.contains("--stream") { return runStream(args) }
        guard let index = args.firstIndex(of: "--transcribe") else { return false }
        let files = args[(index + 1)...].map { URL(fileURLWithPath: $0) }

        Task {
            let transcriber = Transcriber()
            await transcriber.setStatusHandler { status in
                FileHandle.standardError.write("status: \(status)\n".data(using: .utf8)!)
            }
            await transcriber.load()
            for file in files {
                do {
                    let samples = try loadSamples(file)
                    let start = Date()
                    let output = try await transcriber.transcribe(samples)
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    let text = TranscriptCleaner.clean(output.text)
                    print("\(file.lastPathComponent)\t\(ms) ms\t\(output.language ?? "?")\t\(text)")
                } catch {
                    print("\(file.lastPathComponent)\tERROR\t\(error.localizedDescription)")
                }
            }
            exit(0)
        }
        return true
    }

    private static func runStream(_ args: [String]) -> Bool {
        var speed = 1.0
        if let i = args.firstIndex(of: "--speed"), i + 1 < args.count { speed = Double(args[i + 1]) ?? 1 }
        let useContext = args.contains("--context")
        var config = SpeechSegmenter.Config()
        if let i = args.firstIndex(of: "--target"), i + 1 < args.count, let t = Double(args[i + 1]) {
            config.targetSeconds = t
        }
        if let i = args.firstIndex(of: "--short-pause"), i + 1 < args.count, let t = Double(args[i + 1]) {
            config.shortPause = t
        }
        let paragraphs = !args.contains("--no-paragraphs")
        let editor: MLXEditor? = args.contains("--edit") ? MLXEditor() : nil
        let files = args.filter { $0.hasSuffix(".wav") || $0.hasSuffix(".m4a") || $0.hasSuffix(".aiff") }
            .map { URL(fileURLWithPath: $0) }

        Task {
            let transcriber = Transcriber()
            await transcriber.load()
            if let editor { _ = try? await editor.edit("Hola, esto es una prueba de carga.", style: .other) }
            for file in files {
                do {
                    let samples = try loadSamples(file)
                    let edit: DictationStream.Editor? = editor.map { editor in
                        DictationStream.Editor(
                            edit: { TextStructure.cleanUnitEdit(try await editor.edit($0, style: .other)) },
                            list: { try await editor.makeList($0) },
                            structure: { try await editor.paragraphBreaks($0) })
                    }
                    let stream = DictationStream(transcriber: transcriber, editor: edit, useContext: useContext,
                                                 paragraphs: paragraphs, segmenter: config)
                    let block = 1_600
                    var index = 0
                    while index < samples.count {
                        let end = min(index + block, samples.count)
                        await stream.append(Array(samples[index..<end]))
                        index = end
                        try await Task.sleep(nanoseconds: UInt64(0.1 / speed * 1_000_000_000))
                    }
                    let start = Date()
                    let result = try await stream.finish()
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    let audio = Double(samples.count) / 16_000
                    print("### \(file.lastPathComponent)\taudio \(String(format: "%.1f", audio)) s\tsegments \(result.segments)\ttail \(String(format: "%.1f", result.tailSeconds)) s\twait \(ms) ms\t\(result.language ?? "?")\tedits \(result.outcomes.map(\.rawValue).joined(separator: ","))")
                    print(result.text)
                    if editor != nil, result.original != result.text {
                        print("--- original")
                        print(result.original)
                    }
                } catch {
                    print("### \(file.lastPathComponent)\tERROR\t\(error.localizedDescription)")
                }
            }
            exit(0)
        }
        return true
    }

    /// Reads any audio file and converts it to 16 kHz mono Float32.
    static func loadSamples(_ url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!
        guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                           frameCapacity: AVAudioFrameCount(file.length)),
              let converter = AVAudioConverter(from: file.processingFormat, to: target) else { return [] }
        try file.read(into: input)
        let capacity = AVAudioFrameCount(Double(input.frameLength) * 16_000 / file.processingFormat.sampleRate) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return [] }
        var delivered = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if delivered { status.pointee = .endOfStream; return nil }
            delivered = true
            status.pointee = .haveData
            return input
        }
        if let error { throw error }
        guard let channel = output.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: channel[0], count: Int(output.frameLength)))
    }
}
