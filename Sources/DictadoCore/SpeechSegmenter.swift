import Foundation

/// A finished piece of a dictation, ready to be transcribed while the user
/// keeps talking.
public struct SpeechSegment: Equatable, Sendable {
    /// Sample range in the recording (`start` inclusive, `end` exclusive).
    public var start: Int
    public var end: Int
    /// Silence between the previous segment's last speech and this segment's
    /// first speech, in seconds. 0 for the first segment and after a forced cut.
    public var pauseBefore: Double

    public init(start: Int, end: Int, pauseBefore: Double) {
        self.start = start
        self.end = end
        self.pauseBefore = pauseBefore
    }

    public var range: Range<Int> { start..<end }
}

/// Splits a live recording into segments at natural pauses, so each one can be
/// transcribed while the user is still speaking (ADR 0012).
///
/// Rules, checked every 30 ms frame:
/// - A **long pause** (≥ `longPause`) closes the segment if it already holds a
///   bit of speech. These are the candidates for a paragraph break.
/// - A **short pause** (≥ `shortPause`) closes it once it is `targetSeconds`
///   long: fewer, longer segments keep Whisper's context and cost fewer
///   encoder passes.
/// - Past `relaxAfterSeconds`, a **tiny pause** (≥ `relaxedPause`, a breath
///   between words) is enough: someone talking fast and without stopping
///   still gets segments, so the wait after the key stays short.
/// - A segment never grows past `maxSeconds`: it
///   is cut at the quietest frame of its last seconds, to avoid splitting a word.
///
/// Cuts land inside a silence, `padding` after the last speech, so no segment
/// ends mid-word. Segments are contiguous: each one starts exactly where the
/// previous one ended, so no audio is ever dropped, even if a soft syllable is
/// mistaken for silence. Pure logic: no audio APIs, fully unit-tested.
public struct SpeechSegmenter {
    public struct Config: Sendable {
        public var sampleRate: Double = 16_000
        public var frameSeconds: Double = 0.03
        public var shortPause: Double = 0.45
        public var longPause: Double = 1.2
        public var minSegmentSeconds: Double = 1.0
        public var targetSeconds: Double = 12
        /// Speaking without pauses: from this length any breath closes the segment.
        public var relaxAfterSeconds: Double = 12
        public var relaxedPause: Double = 0.2
        /// Hard limit (Whisper reads 30 s windows, but a shorter tail also
        /// means a shorter wait; a cut mid-sentence is joined back by
        /// `TranscriptAssembler` and edited as one unit by `EditUnits`).
        public var maxSeconds: Double = 16
        /// Silence kept after the last speech of a segment before cutting.
        public var padding: Double = 0.25
        /// Never treat frames above this level as silence, whatever the noise floor.
        public var minSilenceRMS: Float = 0.004
        /// A frame is silence below `noiseFloor * noiseFactor` (adapts to quiet
        /// rooms and noisy ones).
        public var noiseFactor: Float = 3
        /// Cap for the noise estimate: in a room louder than this, pauses are
        /// not detected and segments are only cut at `maxSeconds`.
        public var maxNoiseFloor: Float = 0.012

        public init() {}
    }

    public let config: Config
    private let frameLength: Int
    private let paddingSamples: Int

    /// Samples not yet grouped into a full frame.
    private var leftover: [Float] = []
    /// Index of the next sample to be read (= samples consumed so far).
    private var position = 0

    // Current segment.
    private var hasSpeech = false
    private var segmentStart = 0
    /// First speech frame of the current segment (its start may hold silence).
    private var speechStart = 0
    private var lastSpeechEnd = 0
    private var silentFrames = 0
    private var pauseBefore = 0.0
    /// RMS of each frame of the current segment, to find a quiet place for a forced cut.
    private var frameLevels: [(start: Int, rms: Float)] = []

    /// End of the last emitted segment; the next one cannot start before it.
    private var lastCut = 0
    /// End of the last speech of the previous segment, to measure the pause.
    private var previousSpeechEnd: Int?
    private var noiseFloor: Float = 0.002

    public init(config: Config = Config()) {
        self.config = config
        frameLength = Int(config.sampleRate * config.frameSeconds)
        paddingSamples = Int(config.sampleRate * config.padding)
    }

    /// Feeds new samples; returns the segments completed by them.
    public mutating func append(_ samples: [Float]) -> [SpeechSegment] {
        var finished: [SpeechSegment] = []
        leftover.append(contentsOf: samples)
        var offset = 0
        while leftover.count - offset >= frameLength {
            let frame = leftover[offset..<(offset + frameLength)]
            if let segment = process(frame: frame) {
                finished.append(segment)
            }
            offset += frameLength
        }
        leftover.removeFirst(offset)
        return finished
    }

    /// Ends the recording; returns the last segment if it holds any speech.
    public mutating func finish() -> SpeechSegment? {
        let total = position + leftover.count
        if !leftover.isEmpty, rms(leftover[...]) > silenceThreshold {
            if !hasSpeech { startSegment(at: position) }
            lastSpeechEnd = total
        }
        leftover.removeAll()
        position = total
        guard hasSpeech else { return nil }
        let segment = SpeechSegment(start: segmentStart, end: total, pauseBefore: pauseBefore)
        hasSpeech = false
        return segment
    }

    // MARK: - Frames

    private var silenceThreshold: Float {
        max(config.minSilenceRMS, noiseFloor * config.noiseFactor)
    }

    private mutating func process(frame: ArraySlice<Float>) -> SpeechSegment? {
        let frameStart = position
        let frameEnd = position + frame.count
        position = frameEnd
        let level = rms(frame)
        let isSpeech = level > silenceThreshold
        updateNoiseFloor(with: level)

        if isSpeech {
            if !hasSpeech { startSegment(at: frameStart) }
            lastSpeechEnd = frameEnd
            silentFrames = 0
        } else if hasSpeech {
            silentFrames += 1
        } else if seconds(frameEnd - (previousSpeechEnd ?? 0)) > 10 {
            // A very long silence between sentences would fill Whisper's 30 s
            // window: keep only its last 2 s (frames below the silence
            // threshold, never speech).
            lastCut = max(lastCut, frameEnd - Int(2 * config.sampleRate))
        }
        guard hasSpeech else { return nil }
        frameLevels.append((frameStart, level))

        let pause = Double(silentFrames) * config.frameSeconds
        let speechSpan = seconds(lastSpeechEnd - speechStart)

        if pause >= config.longPause, speechSpan >= config.minSegmentSeconds {
            return cut(at: min(lastSpeechEnd + paddingSamples, frameEnd))
        }
        if pause >= config.relaxedPause, speechSpan >= config.relaxAfterSeconds {
            return cut(at: min(lastSpeechEnd + paddingSamples, frameEnd))
        }
        if pause >= config.shortPause, speechSpan >= config.targetSeconds {
            return cut(at: min(lastSpeechEnd + paddingSamples, frameEnd))
        }
        if seconds(frameEnd - segmentStart) >= config.maxSeconds {
            return forcedCut(currentEnd: frameEnd)
        }
        return nil
    }

    private mutating func startSegment(at frameStart: Int) {
        hasSpeech = true
        segmentStart = lastCut
        speechStart = frameStart
        pauseBefore = previousSpeechEnd.map { seconds(frameStart - $0) } ?? 0
        frameLevels.removeAll(keepingCapacity: true)
        silentFrames = 0
    }

    private mutating func cut(at end: Int) -> SpeechSegment {
        let segment = SpeechSegment(start: segmentStart, end: end, pauseBefore: pauseBefore)
        previousSpeechEnd = lastSpeechEnd
        lastCut = end
        hasSpeech = false
        frameLevels.removeAll(keepingCapacity: true)
        return segment
    }

    /// Too long without a pause: cut at the quietest frame of the last 4 s, and
    /// carry on with the rest as a new segment (no pause between them).
    private mutating func forcedCut(currentEnd: Int) -> SpeechSegment {
        let windowStart = currentEnd - Int(4 * config.sampleRate)
        let candidates = frameLevels.filter { $0.start >= max(windowStart, segmentStart + frameLength) }
        let quietest = candidates.min { $0.rms < $1.rms }?.start ?? currentEnd
        let segment = SpeechSegment(start: segmentStart, end: quietest, pauseBefore: pauseBefore)

        lastCut = quietest
        segmentStart = quietest
        speechStart = quietest
        pauseBefore = 0
        previousSpeechEnd = nil
        frameLevels.removeAll { $0.start < quietest }
        // Still inside speech: the new segment starts right away.
        hasSpeech = true
        if lastSpeechEnd < quietest { lastSpeechEnd = quietest }
        return segment
    }

    private mutating func updateNoiseFloor(with level: Float) {
        // Falls fast to quiet frames, rises very slowly (~60 s) and never above
        // `maxNoiseFloor`, so continuous speech is never mistaken for noise.
        if level < noiseFloor {
            noiseFloor = max(level, 0.0005)
        } else {
            noiseFloor = min(noiseFloor + (level - noiseFloor) * 0.0005, config.maxNoiseFloor)
        }
    }

    private func seconds(_ samples: Int) -> Double {
        Double(samples) / config.sampleRate
    }

    private func rms(_ samples: ArraySlice<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        var sum: Float = 0
        for s in samples { sum += s * s }
        return (sum / Float(samples.count)).squareRoot()
    }
}
