import AVFoundation
import DictadoCore
import Foundation

/// Command-line self test that runs audio files through the same pipeline as
/// the app (Transcriber + TranscriptCleaner), without UI or permissions:
///
///     Dictado.app/Contents/MacOS/Dictado --transcribe a.wav [b.wav ...]
enum SelfTest {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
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
