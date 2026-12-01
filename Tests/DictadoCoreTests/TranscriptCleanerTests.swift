import Foundation
import Testing
@testable import DictadoCore

@Suite("Transcript cleaner and audio gate")
struct TranscriptCleanerTests {
    @Test func removesTagsAndExtraWhitespace() {
        #expect(TranscriptCleaner.clean("  [BLANK_AUDIO] Hola,   ¿qué tal? (música) ") == "Hola, ¿qué tal?")
        #expect(TranscriptCleaner.clean("<|endoftext|>Bon dia") == "Bon dia")
    }

    @Test func dropsSubtitleHallucinations() {
        #expect(TranscriptCleaner.clean("Subtítulos realizados por la comunidad de Amara.org") == "")
        #expect(TranscriptCleaner.clean("¡Gracias por ver el video!") == "")
        #expect(TranscriptCleaner.clean("Thanks for watching.") == "")
    }

    @Test func keepsRealShortPhrases() {
        #expect(TranscriptCleaner.clean("Gracias.") == "Gracias.")
        #expect(TranscriptCleaner.clean("Thank you!") == "Thank you!")
    }

    @Test func keepsNormalText() {
        let text = "Crea una función en Swift que lea el archivo de configuración."
        #expect(TranscriptCleaner.clean(text) == text)
    }

    @Test func gateRejectsTapsAndSilence() {
        #expect(!AudioGate.shouldTranscribe(samples: Array(repeating: 0.2, count: 1_000)), "too short")
        #expect(!AudioGate.shouldTranscribe(samples: Array(repeating: 0.0001, count: 16_000)), "silence")
        let speech = (0..<16_000).map { Float(sin(Double($0) / 10)) * 0.1 }
        #expect(AudioGate.shouldTranscribe(samples: speech))
    }

    @Test func latencyPercentiles() {
        let stats = LatencyStats(latencies: [900, 500, 700, 600, 800, 650, 620, 610, 630, 2000])
        #expect(stats.count == 10)
        #expect(stats.medianMs == 630)
        #expect(stats.p90Ms == 900)
        #expect(LatencyStats(latencies: []).medianMs == 0)
    }
}
