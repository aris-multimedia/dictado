import Foundation
import Testing
@testable import DictadoCore

@Suite("Edit verifier")
struct EditVerifierTests {
    @Test func acceptsRemovingFillersAndAddingFormat() {
        let original = "Bueno, o sea, tengo que comprar huevos, harina, leche y pan, ¿vale?"
        let edited = "Tengo que comprar:\n- huevos\n- harina\n- leche\n- pan"
        let result = EditVerifier.check(original: original, edited: edited)
        #expect(result.isValid)
        // "bueno", "o", "sea", "y", "vale" removed.
        #expect(result.removed.count == 5)
    }

    @Test func acceptsRemovingASelfCorrection() {
        let original = "Quedamos el martes, ah no, perdona, el miércoles a las cinco."
        let edited = "Quedamos el miércoles a las cinco."
        let result = EditVerifier.check(original: original, edited: edited)
        #expect(result.isValid)
        // Either "el" can go: the text is the same.
        #expect(EditVerifier.words(original).enumerated()
            .filter { result.removed.contains($0.offset) }.map(\.element).sorted()
            == ["ah", "el", "martes", "no", "perdona"])
    }

    @Test func rejectsInventedWords() {
        let result = EditVerifier.check(
            original: "Revisa el README y sube los cambios.",
            edited: "Revisa el README, corrige las faltas y sube los cambios.")
        #expect(!result.isValid)
    }

    @Test func rejectsReordering() {
        let result = EditVerifier.check(original: "Primero el pan y luego la leche.",
                                        edited: "Primero la leche y luego el pan.")
        #expect(!result.isValid)
    }

    @Test func rejectsTranslation() {
        let result = EditVerifier.check(original: "Y para terminar, recordad el informe.",
                                        edited: "And to finish, remember the report.")
        #expect(!result.isValid)
    }

    @Test func rejectsRemovingTooMuch() {
        let result = EditVerifier.check(
            original: "Mañana tengo que llamar al taller, mandar las fotos del presupuesto y revisar el viaje.",
            edited: "Mañana llamar al taller.")
        #expect(!result.isValid)
        #expect(result.reason?.contains("too much") == true)
    }

    @Test func allowsEndingsOfTheSameWord() {
        // "limpia"/"genera" become infinitives to match "leer" in the list.
        let result = EditVerifier.check(
            original: "El script tiene que leer los datos, limpia los duplicados, genera el informe.",
            edited: "El script tiene que:\n- leer los datos\n- limpiar los duplicados\n- generar el informe")
        #expect(result.isValid)
        #expect(result.changes.values.filter { $0 == .ending }.count == 2)
    }

    @Test func endingsAreNotAnyCloseWord() {
        #expect(!EditVerifier.sameStem("casa", "caso"))
        #expect(!EditVerifier.sameStem("para", "paro"))
        #expect(EditVerifier.sameStem("linea", "lineas"))
        #expect(EditVerifier.sameStem("quita", "quitar"))
    }

    @Test func allowsFixingAccents() {
        let result = EditVerifier.check(original: "Esta claro que si.", edited: "Está claro que sí.")
        #expect(result.isValid)
        #expect(result.changes.values.allSatisfy { $0 == .accent })
    }

    @Test func keywordsFixMisheardNamesOnlyWhenListed() {
        let original = "Revisa el pull request de Jhonatan."
        let edited = "Revisa el pull request de Jonathan."
        #expect(!EditVerifier.check(original: original, edited: edited).isValid)
        let withKeyword = EditVerifier.check(original: original, edited: edited, keywords: ["Jonathan"])
        #expect(withKeyword.isValid)
        #expect(withKeyword.changes.values.contains(.keyword))
    }

    @Test func unchangedTextIsValidWithNothingRemoved() {
        let text = "Gracias."
        let result = EditVerifier.check(original: text, edited: text)
        #expect(result.isValid)
        #expect(result.removed.isEmpty)
    }

    @Test func emptyEditOfRealTextIsRejected() {
        #expect(!EditVerifier.check(original: "Hola, ¿qué tal?", edited: "").isValid)
    }

    @Test func wordsIgnorePunctuationAndListMarks() {
        #expect(EditVerifier.words("- Huevos,\n- l'ordinador (¡ya!)") == ["huevos", "l'ordinador", "ya"])
    }

    @Test func longDictationsAreFast() {
        let sentence = "Esta es una frase de prueba con varias palabras, o sea, bastante normal. "
        let original = String(repeating: sentence, count: 60)   // ~780 words
        let edited = original.replacingOccurrences(of: " o sea,", with: "")
        let start = Date()
        let result = EditVerifier.check(original: original, edited: edited)
        #expect(result.isValid)
        #expect(Date().timeIntervalSince(start) < 1.0)
    }
}
