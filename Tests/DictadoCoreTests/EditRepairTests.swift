import Foundation
import Testing
@testable import DictadoCore

@Suite("Edit repair")
struct EditRepairTests {
    @Test func restoresReplacedWordsInPlace() {
        // Seen in the eval: the model swapped "pulso comando" for "pulse la tecla".
        // "pulse" is an allowed ending of "pulso"; "la tecla" was invented.
        let original = "Quiero que, que la ventana se abra, se abra en la sección de ajustes cuando pulso comando coma."
        let edited = "Quiero que la ventana se abra en la sección de ajustes cuando pulse la tecla coma."
        let repaired = EditRepair.repair(original: original, edited: edited)
        #expect(repaired == "Quiero que la ventana se abra en la sección de ajustes cuando pulse comando coma.")
        #expect(EditVerifier.check(original: original, edited: repaired).isValid)
    }

    @Test func undoesTranslationOfATerm() {
        let original = "Añade un endpoint que devuelva un simple OK con el status 200."
        let edited = "Añade un endpoint que devuelva un simple OK con el estado 200."
        #expect(EditRepair.repair(original: original, edited: edited)
            == "Añade un endpoint que devuelva un simple OK con el status 200.")
    }

    @Test func dropsAddedWordsAndKeepsTheList() {
        let original = "El script tiene que leer los datos, limpia los duplicados, genera el informe."
        let edited = "El script tiene que:\n- leer los datos\n- limpiar los duplicados\n- generar el informe\n- enviarlo por correo"
        let repaired = EditRepair.repair(original: original, edited: edited)
        #expect(repaired == "El script tiene que:\n- leer los datos\n- limpiar los duplicados\n- generar el informe")
        #expect(EditVerifier.check(original: original, edited: repaired).isValid)
    }

    @Test func keepsValidRemovalsAndPunctuation() {
        let original = "Bueno, o sea, revisa el componente del historial, ¿vale? Y añade un test."
        let edited = "Revisa el componente del historial y añade un test unitario."
        let repaired = EditRepair.repair(original: original, edited: edited)
        #expect(repaired == "Revisa el componente del historial y añade un test.")
    }

    @Test func validEditsAreLeftUntouched() {
        let original = "Quedamos el martes, ah no, perdona, el miércoles."
        let edited = "Quedamos el miércoles."
        #expect(EditRepair.repair(original: original, edited: edited) == edited)
    }

    @Test func repairedTextAlwaysPassesTheWordCheck() {
        let original = "Tengo que comprar huevos, harina y leche para el pastel de mañana."
        let edits = [
            "Compra:\n- huevos\n- harina\n- leche",
            "I need to buy eggs, flour and milk.",
            "Tengo que comprar huevos, harina, leche y azúcar para el pastel de mañana.",
        ]
        for edited in edits {
            let repaired = EditRepair.repair(original: original, edited: edited)
            let words = EditVerifier.check(original: original, edited: repaired, maxRemovedFraction: 1)
            #expect(words.isValid, "\(edited) → \(repaired)")
        }
    }
}

@Suite("Edit guard")
struct EditGuardTests {
    @Test func validEditIsPasted() {
        let result = EditGuard.safeText(original: "Eh, compra pan, leche y huevos, ¿vale?",
                                        edited: "Compra:\n- pan\n- leche\n- huevos")
        #expect(result.outcome == .edited)
        #expect(result.text == "Compra:\n- pan\n- leche\n- huevos")
    }

    @Test func inventedWordsAreRepaired() {
        let result = EditGuard.safeText(original: "Revisa el README y sube los cambios.",
                                        edited: "Revisa el README, corrige las faltas y sube los cambios.")
        #expect(result.outcome == .repaired)
        #expect(!result.text.contains("faltas"))
    }

    @Test func unusableEditFallsBackToTheTranscription() {
        let original = "Mañana tengo que llamar al taller, mandar las fotos del presupuesto y revisar el viaje."
        let result = EditGuard.safeText(original: original, edited: "Llamar.")
        #expect(result.outcome == .unchanged)
        #expect(result.text == original)
    }

    @Test func shortTextsAreNotEdited() {
        #expect(!EditGuard.shouldEdit("Vale, gracias."))
        #expect(EditGuard.shouldEdit("Vale, pues revisa el componente del historial, ¿vale?"))
    }

    @Test func listsAtTheEdgeOfASegmentKeepTheirLines() {
        typealias Part = TranscriptAssembler.Part
        let text = TranscriptAssembler.join([
            Part(text: "Tengo que comprar:\n- huevos\n- harina", pauseBefore: 0),
            Part(text: "- leche\n- nata", pauseBefore: 0.5),
            Part(text: "Luego te llamo.", pauseBefore: 0.5),
        ])
        #expect(text == "Tengo que comprar:\n- huevos\n- harina\n- leche\n- nata\n\nLuego te llamo.")
    }
}

@Suite("Editor paragraphs")
struct EditorParagraphTests {
    @Test func joinsTheEditorsParagraphsButKeepsLists() {
        let edited = "Bon dia a tothom.\n\nUs escric per confirmar.\n\nTengo que comprar:\n- huevos\n- harina\n\nLuego te llamo."
        #expect(TranscriptAssembler.keepOnlyListBreaks(edited)
            == "Bon dia a tothom. Us escric per confirmar. Tengo que comprar:\n- huevos\n- harina\n\nLuego te llamo.")
    }

    @Test func plainTextIsUnchanged() {
        let text = "Quedamos el miércoles a las cinco."
        #expect(TranscriptAssembler.keepOnlyListBreaks(text) == text)
    }
}

@Suite("Edit units")
struct EditUnitsTests {
    @Test func aSentenceCutByAPauseIsEditedAsOneUnit() {
        // The real case: a pause in the middle of a shopping list.
        var units = EditUnits()
        #expect(units.add(index: 0, text: "Miro qué queda en la despensa.") == [0])
        #expect(units.add(index: 1, text: "Para la cena hace falta... Tomates, cebolla...") == nil)
        #expect(units.add(index: 2, text: "Ajo, aceite y pan. Lo compro al salir.") == [1, 2])
        #expect(units.flush() == nil)
    }

    @Test func unfinishedTailIsFlushedAtTheEnd() {
        var units = EditUnits()
        #expect(units.add(index: 0, text: "Y entonces lo que haría es") == nil)
        #expect(units.flush() == [0])
    }

    @Test func colonsAndCommasDoNotCloseAUnit() {
        #expect(!EditUnits.closesUnit("Tengo que comprar:"))
        #expect(!EditUnits.closesUnit("leche, huevos,"))
        #expect(!EditUnits.closesUnit("leche, huevos..."))
        #expect(EditUnits.closesUnit("¿Lo has visto?"))
    }

    @Test func veryLongUnitsAreClosedAnyway() {
        var units = EditUnits()
        let long = String(repeating: "palabra ", count: EditUnits.maxWords)
        #expect(units.add(index: 0, text: long) == [0])
    }

    @Test func ellipsisNeverStartsAParagraph() {
        typealias Part = TranscriptAssembler.Part
        let text = TranscriptAssembler.join([
            Part(text: "Para la cena hace falta tomates, cebolla...", pauseBefore: 0),
            Part(text: "Ajo, aceite y pan.", pauseBefore: 2),
        ])
        #expect(text == "Para la cena hace falta tomates, cebolla... Ajo, aceite y pan.")
    }
}

@Suite("Edit punctuation")
struct EditPunctuationTests {
    @Test func doublePeriodIsFixedButEllipsisStays() {
        #expect(EditGuard.tidyPunctuation("Al soltar la tecla.. La solución.") == "Al soltar la tecla. La solución.")
        #expect(EditGuard.tidyPunctuation("Y entonces... nada.") == "Y entonces... nada.")
    }
}

@Suite("List candidates and editor paragraphs")
struct ListCandidatesTests {
    @Test func spotsEnumerationsInsideLongText() {
        let text = "Hoy he tenido reuniones toda la mañana. O sea, para el fin de semana me gustaría preparar la mochila con agua, fruta, crema solar, gorra y chubasquero. Te lo cuento luego."
        #expect(ListCandidates.sentences(in: text)
            == ["O sea, para el fin de semana me gustaría preparar la mochila con agua, fruta, crema solar, gorra y chubasquero."])
    }

    @Test func recognisesListsInEveryLanguage() {
        #expect(ListCandidates.looksLikeEnumeration("Tengo que comprar huevos, harina y leche."))
        #expect(ListCandidates.looksLikeEnumeration("Per al sopar necessitem tomàquets, ceba, all i oli d'oliva."))
        #expect(ListCandidates.looksLikeEnumeration("The release needs updated docs, a changelog and a signed build."))
        #expect(ListCandidates.looksLikeEnumeration("Necesito pan, leche, huevos, aceite."))
    }

    @Test func ignoresCommasThatAreNotAList() {
        #expect(!ListCandidates.looksLikeEnumeration("Hola, Marta, buenos días."))
        #expect(!ListCandidates.looksLikeEnumeration("Pero, como te decía, mañana vamos."))
        #expect(!ListCandidates.looksLikeEnumeration("Compra pan y leche cuando vuelvas."))
        #expect(!ListCandidates.looksLikeEnumeration("Tengo que comprar:\n- huevos\n- leche"))
    }

    @Test func keepsRealParagraphsAndJoinsLoneSentences() {
        let edited = "Bon dia a tothom.\n\nUs escric per confirmar que dijous farem la presentació a la universitat amb tot l'equip.\n\nYo utilizo Whisperflow y noto mucho cómo estructura los párrafos cuando lo uso cada día."
        #expect(TranscriptAssembler.tidyParagraphs(edited)
            == "Bon dia a tothom. Us escric per confirmar que dijous farem la presentació a la universitat amb tot l'equip.\n\nYo utilizo Whisperflow y noto mucho cómo estructura los párrafos cuando lo uso cada día.")
    }

    @Test func listsSurviveTidying() {
        let edited = "Tengo que comprar:\n- leche\n- huevos\n\nLuego te llamo."
        #expect(TranscriptAssembler.tidyParagraphs(edited) == "Tengo que comprar:\n- leche\n- huevos\n\nLuego te llamo.")
    }
}

@Suite("List replacement")
struct ListReplacementTests {
    @Test func listGoesInPlaceAsItsOwnBlock() {
        let text = "Hoy salgo pronto. Para la excursión llevo agua, fruta y crema solar. Te escribo al llegar."
        let sentence = "Para la excursión llevo agua, fruta y crema solar."
        let list = "Para la excursión llevo:\n- agua\n- fruta\n- crema solar"
        #expect(ListCandidates.replace(sentence, with: list, in: text)
            == "Hoy salgo pronto.\n\nPara la excursión llevo:\n- agua\n- fruta\n- crema solar\n\nTe escribo al llegar.")
    }
}

@Suite("List edge cases")
struct ListEdgeCaseTests {
    @Test func quotedWordsAreNotItems() {
        #expect(!ListCandidates.looksLikeEnumeration("Cuando digo «ah, no, perdona», quítalo del texto final."))
    }

    @Test func oxfordCommaIsAList() {
        #expect(ListCandidates.looksLikeEnumeration("The release needs three things: updated docs, a changelog, and a signed build."))
    }

    @Test func aPhraseSplitIntoWordsIsNotAList() {
        #expect(!ListCandidates.isPlausibleList("Cuando digo «ah, no, perdona»:\n- quítalo\n- del\n- texto\n- final"))
        #expect(ListCandidates.isPlausibleList("Tengo que comprar:\n- leche\n- huevos\n- pan"))
    }
}
