import Foundation
import Testing
@testable import DictadoCore

@Suite("Text structure")
struct TextStructureTests {
    @Test func paragraphBreaksNeedEnoughTextBefore() {
        let sentences = [
            "La primera versión ya iba bien y las animaciones funcionaban sin problemas desde el principio.",   // 14
            "Quiero decir que antes de todos estos cambios la app ya era rápida y estable.",          // 15
            "Cambiando de tema, mañana tengo dentista a las nueve.",
        ]
        // A break before 2 leaves 14 words: too short. Before 3: 29 words, fine.
        let text = TextStructure.paragraphs(sentences, breaks: [2, 3])
        #expect(text == sentences[0] + " " + sentences[1] + "\n\n" + sentences[2])
    }

    @Test func lowercaseSentenceNeverStartsAParagraph() {
        let first = String(repeating: "palabra ", count: 30).trimmingCharacters(in: .whitespaces) + "."
        let text = TextStructure.paragraphs([first, "y sigo con la misma idea."], breaks: [2])
        #expect(!text.contains("\n\n"))
    }

    @Test func listsAlwaysStandApart() {
        let text = TextStructure.paragraphs(["Hoy compro varias cosas.", "Tengo que comprar:\n- pan\n- leche\n- huevos", "Luego te llamo."], breaks: [])
        #expect(text == "Hoy compro varias cosas.\n\nTengo que comprar:\n- pan\n- leche\n- huevos\n\nLuego te llamo.")
    }

    @Test func splitsSentencesButNotEllipsisOrLists() {
        #expect(TextStructure.sentences("Hola. Lo pienso... y sigo. ¿Vale?")
            == ["Hola.", "Lo pienso... y sigo.", "¿Vale?"])
        #expect(TextStructure.sentences("Compra:\n- pan\n- leche\n- huevos\n\nAdiós.").count == 2)
    }

    @Test func readsTheModelsAnswer() {
        #expect(TextStructure.breakNumbers(from: "3, 7") == [3, 7])
        #expect(TextStructure.breakNumbers(from: "none").isEmpty)
    }

    @Test func capitalizesSentenceStarts() {
        #expect(TextStructure.capitalizeSentenceStarts("¿me explico? y esto.\n\nvale... sigo")
            == "¿Me explico? Y esto.\n\nVale... sigo")
    }

    @Test func weakListsGoBackToProse() {
        let chopped = "Lo que comentas:\n- si ya está listo el informe de ventas del trimestre pasado\n- y lo de mover la reunión con el cliente al jueves"
        #expect(TextStructure.unwrapWeakLists(chopped)
            == "Lo que comentas si ya está listo el informe de ventas del trimestre pasado y lo de mover la reunión con el cliente al jueves")
        let real = "Compra:\n- pan\n- leche\n- huevos"
        #expect(TextStructure.unwrapWeakLists(real) == real)
    }

    @Test func removingAWholeSentenceIsRejected() {
        let original = "Y lo del presupuesto, ¿hay forma de cerrarlo esta semana? Porque el cliente tiene prisa."
        let edited = "Y lo del presupuesto. Porque el cliente tiene prisa."
        let check = EditVerifier.check(original: original, edited: edited)
        #expect(!check.isValid)
        #expect(check.reason?.contains("sentence") == true)
        // Short tag questions are fillers and may go.
        #expect(EditVerifier.check(original: "Lo tengo. ¿Vale? Mañana te llamo.", edited: "Lo tengo. Mañana te llamo.").isValid)
    }
}
