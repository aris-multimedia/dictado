import Foundation
import Testing
@testable import DictadoCore

/// Synthetic audio: "speech" is a 220 Hz tone, silence is faint noise.
private enum Signal {
    static let rate = 16_000.0

    static func speech(_ seconds: Double) -> [Float] {
        (0..<Int(seconds * rate)).map { Float(0.1 * sin(2 * .pi * 220 * Double($0) / rate)) }
    }

    static func silence(_ seconds: Double) -> [Float] {
        var seed: UInt32 = 7
        return (0..<Int(seconds * rate)).map { _ in
            seed = seed &* 1_103_515_245 &+ 12_345
            return (Float(seed % 1_000) / 1_000 - 0.5) * 0.002
        }
    }

    static func seconds(_ samples: Int) -> Double { Double(samples) / rate }
}

/// Feeds the audio in 100 ms blocks, like the microphone does.
private func segment(_ audio: [Float], config: SpeechSegmenter.Config = .init()) -> [SpeechSegment] {
    var segmenter = SpeechSegmenter(config: config)
    var segments: [SpeechSegment] = []
    var index = 0
    while index < audio.count {
        let end = min(index + 1_600, audio.count)
        segments += segmenter.append(Array(audio[index..<end]))
        index = end
    }
    if let last = segmenter.finish() { segments.append(last) }
    return segments
}

@Suite("Speech segmenter")
struct SpeechSegmenterTests {
    @Test func longPauseClosesASegment() {
        let audio = Signal.speech(5) + Signal.silence(2) + Signal.speech(4)
        let segments = segment(audio)
        #expect(segments.count == 2)
        #expect(segments[1].pauseBefore >= 1.9 && segments[1].pauseBefore <= 2.1)
        #expect(segments[0].pauseBefore == 0)
    }

    @Test func shortPauseOnlyClosesLongSegments() {
        // 6 s + short pause: under the 12 s target, stays one segment.
        let short = Signal.speech(6) + Signal.silence(0.6) + Signal.speech(4)
        #expect(segment(short).count == 1)

        // 13 s + short pause: over the target, cut at the pause.
        let long = Signal.speech(13) + Signal.silence(0.6) + Signal.speech(4)
        let segments = segment(long)
        #expect(segments.count == 2)
        #expect(segments[1].pauseBefore < SpeechSegmenter.Config().longPause)
    }

    @Test func neverExceedsWhisperWindow() {
        let segments = segment(Signal.speech(70))
        #expect(segments.count >= 3)
        for s in segments {
            #expect(Signal.seconds(s.end - s.start) <= SpeechSegmenter.Config().maxSeconds + 0.01)
        }
    }

    @Test func fastSpeechIsCutAtABreath() {
        // Talking fast: only 0.25 s breaths. Under 12 s they are ignored;
        // past 12 s a breath closes the segment.
        let audio = Signal.speech(8) + Signal.silence(0.25) + Signal.speech(6) + Signal.silence(0.25) + Signal.speech(4)
        let segments = segment(audio)
        #expect(segments.count == 2)
        #expect(Signal.seconds(segments[0].end) > 14 && Signal.seconds(segments[0].end) < 15)
    }

    @Test func segmentsAreContiguousAndCoverAllAudio() {
        let audio = Signal.speech(3) + Signal.silence(1.5) + Signal.speech(14) + Signal.silence(0.5)
            + Signal.speech(40) + Signal.silence(2)
        let segments = segment(audio)
        #expect(segments.first?.start == 0)
        for (a, b) in zip(segments, segments.dropFirst()) {
            #expect(a.end == b.start, "no gaps and no overlaps")
        }
        // Trailing silence after the last word carries no speech and is dropped.
        let lastSpeechEnd = audio.count - Int(2 * Signal.rate)
        #expect((segments.last?.end ?? 0) >= lastSpeechEnd)
    }

    @Test func cutsLandInsideTheSilence() {
        let audio = Signal.speech(5) + Signal.silence(2) + Signal.speech(4)
        let first = segment(audio)[0]
        // Ends after the speech (5 s) plus a little padding, before the next speech (7 s).
        #expect(Signal.seconds(first.end) > 5.0 && Signal.seconds(first.end) < 6.0)
    }

    @Test func silenceOnlyProducesNothing() {
        #expect(segment(Signal.silence(5)).isEmpty)
    }

    @Test func briefSoundBeforeALongPauseIsNotLost() {
        // A short "Vale." then a long pause: too short to be its own segment,
        // so it travels with the next one instead of being dropped.
        let audio = Signal.speech(0.4) + Signal.silence(2) + Signal.speech(3)
        let segments = segment(audio)
        #expect(segments.count == 1)
        #expect(segments[0].start == 0)
    }

    @Test func veryLongSilenceIsTrimmedButSpeechIsKept() {
        let audio = Signal.speech(3) + Signal.silence(1.5) + Signal.silence(40) + Signal.speech(3)
        let segments = segment(audio)
        #expect(segments.count == 2)
        // The second segment keeps ~2 s of lead-in, not 40 s of silence.
        #expect(Signal.seconds(segments[1].end - segments[1].start) < 6, "\(segments.map { (Signal.seconds($0.start), Signal.seconds($0.end), $0.pauseBefore) })")
        #expect(segments[1].pauseBefore > 40)
    }

    @Test func blockSizeDoesNotChangeTheResult() {
        let audio = Signal.speech(13) + Signal.silence(0.6) + Signal.speech(3) + Signal.silence(1.5) + Signal.speech(2)
        var whole = SpeechSegmenter()
        var bulk = whole.append(audio)
        if let last = whole.finish() { bulk.append(last) }
        #expect(bulk == segment(audio))
    }
}

@Suite("Transcript assembler")
struct TranscriptAssemblerTests {
    typealias Part = TranscriptAssembler.Part

    @Test func longPauseAfterASentenceStartsAParagraph() {
        let text = TranscriptAssembler.join([
            Part(text: "Primera idea.", pauseBefore: 0),
            Part(text: "Segunda idea.", pauseBefore: 2),
        ], minParagraphWords: 0)
        #expect(text == "Primera idea.\n\nSegunda idea.")
    }

    @Test func aPauseAfterAShortParagraphIsJustThinking() {
        // A pause after a couple of sentences is usually someone thinking:
        // a paragraph needs some body first.
        let text = TranscriptAssembler.join([
            Part(text: "Déjame pensar.", pauseBefore: 0),
            Part(text: "Pero sigo con la misma idea.", pauseBefore: 2.5),
        ])
        #expect(text == "Déjame pensar. Pero sigo con la misma idea.")
    }

    @Test func longPauseMidSentenceIsJustASpace() {
        let text = TranscriptAssembler.join([
            Part(text: "Y luego", pauseBefore: 0),
            Part(text: "el martes vamos.", pauseBefore: 2),
        ])
        #expect(text == "Y luego el martes vamos.")
    }

    @Test func lowercaseStartContinuesTheSentence() {
        // A pause to think right after a period: the next segment goes on in
        // lowercase, so it is the same sentence, not a new paragraph.
        let text = TranscriptAssembler.join([
            Part(text: "He revisado el informe de ventas.", pauseBefore: 0),
            Part(text: "que me mandaste ayer.", pauseBefore: 2),
        ])
        #expect(text == "He revisado el informe de ventas, que me mandaste ayer.")
    }

    @Test func shortPauseIsASpace() {
        let text = TranscriptAssembler.join([
            Part(text: "Hola.", pauseBefore: 0),
            Part(text: "¿Qué tal?", pauseBefore: 0.5),
        ])
        #expect(text == "Hola. ¿Qué tal?")
    }

    @Test func paragraphsCanBeTurnedOff() {
        let text = TranscriptAssembler.join([
            Part(text: "Uno.", pauseBefore: 0),
            Part(text: "Dos.", pauseBefore: 3),
        ], paragraphs: false)
        #expect(text == "Uno. Dos.")
    }

    @Test func skipsEmptyPartsAndTrims() {
        let text = TranscriptAssembler.join([
            Part(text: "  Hola. ", pauseBefore: 0),
            Part(text: "", pauseBefore: 2),
            Part(text: "Adiós.", pauseBefore: 2),
        ], minParagraphWords: 0)
        #expect(text == "Hola.\n\nAdiós.")
    }

    @Test func repairsMarksOfACutMidSentence() {
        // Whisper closes every segment with a period and opens with a capital.
        #expect(TranscriptAssembler.join([
            Part(text: "Notarizarla con Apple.", pauseBefore: 0),
            Part(text: "que son 99 dólares al año.", pauseBefore: 0.5),
        ]) == "Notarizarla con Apple, que son 99 dólares al año.")
        #expect(TranscriptAssembler.join([
            Part(text: "La reunión es en Barcelona,", pauseBefore: 0),
            Part(text: "A las 10 de la mañana.", pauseBefore: 0.5),
        ]) == "La reunión es en Barcelona, a las 10 de la mañana.")
    }

    @Test func leavesProperNounsAndRealSentencesAlone() {
        #expect(TranscriptAssembler.join([
            Part(text: "Se lo he dicho a todos,", pauseBefore: 0),
            Part(text: "Laura también lo sabe.", pauseBefore: 0.5),
        ]) == "Se lo he dicho a todos, Laura también lo sabe.")
        #expect(TranscriptAssembler.join([
            Part(text: "Fin de la primera parte.", pauseBefore: 0),
            Part(text: "Empieza la segunda.", pauseBefore: 0.5),
        ]) == "Fin de la primera parte. Empieza la segunda.")
        #expect(TranscriptAssembler.join([
            Part(text: "It works on my Mac,", pauseBefore: 0),
            Part(text: "I think.", pauseBefore: 0.5),
        ]) == "It works on my Mac, I think.")
        #expect(TranscriptAssembler.join([
            Part(text: "Y entonces...", pauseBefore: 0),
            Part(text: "nada.", pauseBefore: 0.5),
        ]) == "Y entonces... nada.")
    }

    @Test func sentenceEndsInsideQuotes() {
        #expect(TranscriptAssembler.endsSentence("Dijo «vale.»"))
        #expect(TranscriptAssembler.endsSentence("¿En serio?"))
        #expect(!TranscriptAssembler.endsSentence("y entonces"))
    }
}
