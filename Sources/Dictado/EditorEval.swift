import Darwin
import DictadoCore
import Foundation
import MLX

/// Command-line tools to compare editor models on bench/editor (ADR 0013):
///
///     Dictado --editor-prompt                         # instructions as JSON, for other runners
///     Dictado --edit-run apple|mlx|pipeline cases.jsonl > out.jsonl
///     Dictado --edit-score cases.jsonl out.jsonl      # Markdown report
///     Dictado --editor-memory                         # memory before/after releasing the MLX model
///
/// MLX models are run by bench/editor/run_mlx.py with the same instructions;
/// every backend is scored here, with the same `EditVerifier`.
enum EditorEval {
    struct Case: Codable {
        var id: String
        var style: String
        var tags: [String]
        var input: String
        var expected: String
    }

    struct Output: Codable {
        var id: String
        var output: String
        var ms: Int
        var error: String?
    }

    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        if args.contains("--editor-memory") {
            Task {
                await memoryCheck()
                exit(0)
            }
            return true
        }
        if args.contains("--editor-prompt") {
            printPrompt()
            exit(0)
        }
        if let i = args.firstIndex(of: "--edit-run"), i + 2 < args.count {
            let backend = args[i + 1], file = args[i + 2]
            Task {
                await run(backend: backend, casesFile: file)
                exit(0)
            }
            return true
        }
        if let i = args.firstIndex(of: "--edit-score"), i + 2 < args.count {
            score(casesFile: args[i + 1], resultsFile: args[i + 2])
            exit(0)
        }
        return false
    }

    // MARK: - Prompt

    private static func printPrompt() {
        var styles: [String: String] = [:]
        for style in EditorPrompt.Style.allCases {
            styles[style.rawValue] = EditorPrompt.userMessage(text: "{{TEXT}}", style: style)
        }
        let json: [String: Any] = ["instructions": EditorPrompt.instructions, "user": styles]
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        print(String(data: data, encoding: .utf8)!)
    }

    // MARK: - Memory

    /// Loads the MLX editor, edits one sentence, releases it and prints the
    /// process footprint (what Activity Monitor shows) at each step, to check
    /// that turning the editor off really gives the memory back (0.2.2).
    private static func memoryCheck() async {
        guard MLXEditor.isDownloaded else {
            FileHandle.standardError.write("The editor model is not downloaded.\n".data(using: .utf8)!)
            return
        }
        func row(_ step: String) {
            let mb = { (bytes: Int) in bytes / 1_048_576 }
            print("\(step.padding(toLength: 22, withPad: " ", startingAt: 0)) footprint \(mb(footprint())) MB · MLX active \(mb(Memory.activeMemory)) MB · MLX cache \(mb(Memory.cacheMemory)) MB")
            fflush(stdout)
        }
        let mlx = MLXEditor()
        row("start")
        // Three rounds: the last buffers can be freed a moment after release()
        // runs, and a single round once hid that.
        for round in 1...3 {
            _ = try? await mlx.edit("Eh, bueno, pues mañana te llamo, digo, el jueves.", style: .chat)
            row("\(round). after an edit")
            await mlx.release()
            try? await Task.sleep(for: .seconds(2))
            row("\(round). after release")
        }
    }

    /// The process's physical footprint, the "Memory" column of Activity Monitor.
    private static func footprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }

    // MARK: - Run

    private static func run(backend: String, casesFile: String) async {
        let mlx = MLXEditor()
        let edit: (String, EditorPrompt.Style) async throws -> String
        switch backend {
        case "apple":
            if let reason = AppleEditor.unavailableReason {
                FileHandle.standardError.write("Apple model unavailable: \(reason)\n".data(using: .utf8)!)
                return
            }
            edit = { try await AppleEditor.edit($0, style: $1) }
        case "mlx":
            edit = { try await mlx.edit($0, style: $1) }
        case "pipeline":
            // As in the app: edit, tidy paragraphs, then each list on its own.
            edit = { text, style in
                let editor = DictationStream.Editor(
                    edit: { TextStructure.cleanUnitEdit(try await mlx.edit($0, style: style), keepLayout: style == .email) },
                    list: { try await mlx.makeList($0) },
                    structure: { try await mlx.paragraphBreaks($0) })
                guard let safe = await DictationStream.edit(text, with: editor) else { throw CancellationError() }
                // As in the app, paragraphs from one pass over the whole text.
                return await DictationStream.structure(safe.text, with: editor) ?? safe.text
            }
        default:
            FileHandle.standardError.write("Unknown backend \(backend) (apple, mlx)\n".data(using: .utf8)!)
            return
        }
        // Warm-up so the first case does not pay the model load.
        _ = try? await edit("Hola.", .chat)
        let encoder = JSONEncoder()
        for item in load([Case].self, casesFile) {
            let start = Date()
            var output = Output(id: item.id, output: "", ms: 0)
            do {
                output.output = try await edit(item.input, EditorPrompt.Style(rawValue: item.style) ?? .other)
            } catch {
                output.error = "\(error)"
            }
            output.ms = Int(Date().timeIntervalSince(start) * 1000)
            print(String(data: try! encoder.encode(output), encoding: .utf8)!)
            fflush(stdout)
        }
    }

    // MARK: - Score

    private static func score(casesFile: String, resultsFile: String) {
        let cases = load([Case].self, casesFile)
        let results = Dictionary(load([Output].self, resultsFile).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        var rows: [String] = []
        var valid = 0, repaired = 0, fellBack = 0, scored = 0, overCases = 0, overWords = 0, underWords = 0, goldRemoved = 0
        var listCases = 0, listOK = 0, falseLists = 0, paraCases = 0, paraOK = 0
        var unchangedCases = 0, unchangedOK = 0, errors = 0
        var latencies: [Int] = [], similarity: [Double] = []
        var invalidGold: [String] = []

        for item in cases {
            let gold = EditVerifier.check(original: item.input, edited: item.expected)
            if !gold.isValid { invalidGold.append("\(item.id): \(gold.reason ?? "")") }
            guard let result = results[item.id] else { continue }
            scored += 1
            latencies.append(result.ms)
            if let error = result.error {
                errors += 1
                rows.append("| \(item.id) | error | | | | | \(result.ms) | \(error.prefix(60)) |")
                continue
            }
            // What the app would paste: the edit, else its repair, else the dictation.
            let direct = EditVerifier.check(original: item.input, edited: result.output)
            var final = result.output
            var status = "✓"
            if direct.isValid {
                valid += 1
            } else {
                let fixed = EditRepair.repair(original: item.input, edited: result.output)
                if EditVerifier.check(original: item.input, edited: fixed).isValid {
                    repaired += 1
                    final = fixed
                    status = "reparada (\(direct.reason ?? ""))"
                } else {
                    fellBack += 1
                    final = item.input
                    status = "✗ sin editar (\(direct.reason ?? ""))"
                }
            }
            let check = EditVerifier.check(original: item.input, edited: final)
            let words = EditVerifier.words(item.input)
            let goldWords = gold.removed.map { words[$0] }
            goldRemoved += goldWords.count
            var over = "", under = ""
            do {
                let modelWords = check.removed.map { words[$0] }
                let o = subtract(modelWords, goldWords), u = subtract(goldWords, modelWords)
                overWords += o.count
                underWords += u.count
                if !o.isEmpty { overCases += 1 }
                over = o.joined(separator: " ")
                under = u.joined(separator: " ")
            }
            let goldList = listItems(item.expected), outList = listItems(final)
            if goldList > 0 {
                listCases += 1
                if outList == goldList { listOK += 1 }
            } else if outList > 0 {
                falseLists += 1
            }
            let goldParas = paragraphs(item.expected)
            if goldParas > 1 {
                paraCases += 1
                if paragraphs(final) == goldParas { paraOK += 1 }
            }
            if item.input == item.expected {
                unchangedCases += 1
                if normalized(final) == normalized(item.input) { unchangedOK += 1 }
            }
            let sim = similarityRatio(normalized(final), normalized(item.expected))
            similarity.append(sim)
            rows.append("| \(item.id) | \(status) | \(over) | \(under) | \(outList)/\(goldList) | \(paragraphs(final))/\(goldParas) | \(result.ms) | \(Int(sim * 100)) % |")
        }

        latencies.sort()
        func pct(_ a: Int, _ b: Int) -> String { b == 0 ? "—" : "\(a)/\(b) (\(Int(Double(a) / Double(b) * 100)) %)" }
        let median = latencies.isEmpty ? 0 : latencies[latencies.count / 2]
        let p90 = latencies.isEmpty ? 0 : latencies[min(latencies.count - 1, Int(Double(latencies.count) * 0.9))]
        let meanSim = similarity.isEmpty ? 0 : similarity.reduce(0, +) / Double(similarity.count)

        print("## Resumen\n")
        print("| Métrica | Valor |\n|---|---|")
        print("| Ediciones válidas a la primera | \(pct(valid, scored)) |")
        print("| Reparadas (cambiaba palabras; se restauran) | \(repaired) |")
        print("| Sin editar (se pega lo dictado) | \(fellBack) |")
        print("| Errores del modelo | \(errors) |")
        print("| Casos con borrados indebidos | \(overCases) (\(overWords) palabras) |")
        print("| Palabras que debía quitar y dejó | \(underWords) de \(goldRemoved) |")
        print("| Listas correctas | \(pct(listOK, listCases)) |")
        print("| Listas inventadas | \(falseLists) |")
        print("| Párrafos correctos | \(pct(paraOK, paraCases)) |")
        print("| Textos limpios que no tocó | \(pct(unchangedOK, unchangedCases)) |")
        print("| Parecido medio con el esperado | \(Int(meanSim * 100)) % |")
        print("| Latencia mediana / p90 | \(median) ms / \(p90) ms |")
        if !invalidGold.isEmpty {
            print("\n**Casos esperados que no pasan el verificador (revisar la batería):** \(invalidGold.joined(separator: "; "))")
        }
        print("\nMétricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.")
        print("\n## Por caso\n")
        print("| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |")
        print("|---|---|---|---|---|---|---|---|")
        rows.forEach { print($0) }
    }

    // MARK: - Helpers

    private static func load<T: Decodable>(_ type: [T].Type, _ path: String) -> [T] where T: Decodable {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        let decoder = JSONDecoder()
        return text.split(separator: "\n").compactMap { try? decoder.decode(T.self, from: Data($0.utf8)) }
    }

    private static func subtract(_ a: [String], _ b: [String]) -> [String] {
        var remaining = b
        return a.filter { word in
            if let i = remaining.firstIndex(of: word) { remaining.remove(at: i); return false }
            return true
        }
    }

    static func listItems(_ text: String) -> Int {
        text.split(separator: "\n").filter {
            let line = $0.trimmingCharacters(in: .whitespaces)
            return line.hasPrefix("- ") || line.hasPrefix("• ") || line.hasPrefix("* ")
        }.count
    }

    static func paragraphs(_ text: String) -> Int {
        text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    private static func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func similarityRatio(_ a: String, _ b: String) -> Double {
        let longest = max(a.count, b.count)
        guard longest > 0 else { return 1 }
        return 1 - Double(EditVerifier.levenshtein(a, b)) / Double(longest)
    }
}
