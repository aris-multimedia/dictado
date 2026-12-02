import DictadoCore
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// The AI editor backed by Apple's on-device model (Foundation Models,
/// macOS 26 with Apple Intelligence). See ADR 0013.
///
/// Every call uses a fresh session: dictations are independent and an old
/// conversation would only add latency and bias.
enum AppleEditor {
    enum EditorError: LocalizedError {
        case unavailable(String)
        var errorDescription: String? {
            switch self {
            case .unavailable(let reason): return "El modelo de Apple no está disponible: \(reason)"
            }
        }
    }

    /// nil if it can be used on this Mac, otherwise the reason.
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return nil
            case .unavailable(let reason): return "\(reason)"
            }
        }
        return "requiere macOS 26"
        #else
        return "compilado sin Foundation Models"
        #endif
    }

    static func edit(_ text: String, style: EditorPrompt.Style) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            guard unavailableReason == nil else { throw EditorError.unavailable(unavailableReason ?? "") }
            let session = LanguageModelSession(instructions: EditorPrompt.instructions)
            let response = try await session.respond(
                to: EditorPrompt.userMessage(text: text, style: style),
                options: GenerationOptions(temperature: 0))
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        throw EditorError.unavailable(unavailableReason ?? "")
    }
}
