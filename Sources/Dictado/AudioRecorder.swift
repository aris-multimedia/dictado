import AVFoundation
import DictadoCore

/// Captures the microphone and converts it on the fly to 16 kHz mono Float32,
/// the format Whisper expects.
///
/// A new `AVAudioEngine` is created for every recording: it costs a few
/// milliseconds and avoids stale state when the input device changes
/// (AirPods connected, USB mic unplugged...).
final class AudioRecorder {
    /// Called from the audio thread with the RMS level of each buffer.
    var onLevel: ((Float) -> Void)?
    /// Called from the audio thread with every converted block (16 kHz mono),
    /// in order, so a dictation can be transcribed while it is being recorded.
    var onSamples: (([Float]) -> Void)?

    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private var samples: [Float] = []
    private let lock = NSLock()
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!

    private(set) var isRecording = false

    func start() throws {
        guard !isRecording else { return }
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw RecorderError.noInputDevice
        }
        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw RecorderError.unsupportedFormat
        }

        lock.withLock { samples.removeAll(keepingCapacity: true) }
        self.converter = converter
        self.engine = engine

        input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            self?.process(buffer)
        }
        engine.prepare()
        try engine.start()
        isRecording = true
    }

    /// Stops recording and returns everything captured since `start()`.
    func stop() -> [Float] {
        guard isRecording, let engine else { return [] }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
        converter = nil
        isRecording = false
        return lock.withLock { samples }
    }

    private func process(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        // Feed exactly one input buffer per call; `.noDataNow` keeps the
        // resampler's internal state so consecutive buffers join seamlessly.
        var delivered = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if delivered {
                status.pointee = .noDataNow
                return nil
            }
            delivered = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, let channel = output.floatChannelData, output.frameLength > 0 else { return }

        let chunk = Array(UnsafeBufferPointer(start: channel[0], count: Int(output.frameLength)))
        lock.withLock { samples.append(contentsOf: chunk) }
        onSamples?(chunk)
        onLevel?(AudioGate.rms(chunk))
    }

    enum RecorderError: LocalizedError {
        case noInputDevice
        case unsupportedFormat

        var errorDescription: String? {
            switch self {
            case .noInputDevice: return "No hay ningún micrófono disponible."
            case .unsupportedFormat: return "El formato de audio del micrófono no es compatible."
            }
        }
    }
}
