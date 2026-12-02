import AppKit
import DictadoCore
import SwiftUI

/// The scrolling page of the main window: whatever header it is given, the
/// figures card and the history grouped by day. Search is the native macOS
/// field in the window toolbar (⌘F focuses it).
struct HistoryView<Header: View>: View {
    @ObservedObject var controller: AppController
    var search = ""
    @ViewBuilder var header: Header

    @State private var items: [Dictation] = []
    @State private var summary = HistorySummary.Data.empty
    @State private var copiedID: Int64?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 24)

                if summary.count > 0 {
                    HistorySummary(data: summary)
                        .padding(.bottom, 30)
                }

                Text(search.isEmpty ? "Historial" : "Resultados")
                    .font(Theme.display(26))
                    .padding(.bottom, 6)

                if items.isEmpty {
                    emptyState
                } else {
                    ForEach(HistoryGrouping.byDay(items), id: \.day) { group in
                        dayGroup(group)
                    }
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear(perform: reload)
        .onChange(of: search) { reload() }
        .onChange(of: controller.historyVersion) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { reload() }
        }
    }

    // MARK: Pieces

    private func dayGroup(_ group: HistoryGrouping.Group) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(HistoryGrouping.title(for: group.day))
                .font(Theme.text(12, .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                ForEach(group.items) { item in
                    HistoryRow(item: item, copied: copiedID == item.id) { copy(item) }
                        .contextMenu {
                            Button("Copiar") { copy(item) }
                            if let original = item.originalText {
                                // The AI editor changed it: the transcription is kept too.
                                Button("Copiar lo que dije, sin editar") { copy(item, text: original) }
                            }
                            Button("Borrar", role: .destructive) { delete(item) }
                        }
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                                removal: .opacity))
                    if item.id != group.items.last?.id {
                        Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 52)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .card()
        }
        .padding(.top, 6)
        .padding(.bottom, 16)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: search.isEmpty ? "waveform" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
            Text(search.isEmpty ? "Todavía no hay dictados" : "Sin resultados")
                .font(Theme.display(22))
            Text(search.isEmpty
                 ? "Mantén pulsado ⌥ derecho y habla. Lo que dictes aparecerá aquí."
                 : "Ningún dictado contiene «\(search)».")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .card()
        .padding(.top, 6)
    }

    // MARK: Actions

    private func reload() {
        guard let history = controller.history else { return }
        items = (try? history.recent(limit: 500, search: search)) ?? []
        let all = (try? history.recent(limit: 1_000)) ?? []
        summary = HistorySummary.Data(count: (try? history.count()) ?? 0, recent: all)
    }

    private func copy(_ item: Dictation, text: String? = nil) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text ?? item.text, forType: .string)
        withAnimation { copiedID = item.id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if copiedID == item.id { withAnimation { copiedID = nil } }
        }
    }

    private func delete(_ item: Dictation) {
        try? controller.history?.delete(id: item.id)
        withAnimation { reload() }
    }
}

// MARK: - Components (also used by the portfolio asset renderer)

/// Real figures in a card: how much you dictate and how fast it is, plus a
/// small line with the latency of the latest dictations.
struct HistorySummary: View {
    struct Data: Equatable {
        var count: Int
        var words: Int
        var stats: LatencyStats
        /// Latencies of the latest dictations, oldest first.
        var trend: [Int]

        static let empty = Data(count: 0, recent: [])

        init(count: Int, words: Int, stats: LatencyStats, trend: [Int] = []) {
            self.count = count
            self.words = words
            self.stats = stats
            self.trend = trend
        }

        init(count: Int, recent: [Dictation]) {
            self.count = count
            words = recent.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
            stats = LatencyStats(latencies: recent.map(\.latencyMs))
            trend = recent.prefix(30).reversed().map(\.latencyMs)
        }
    }

    let data: Data

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            metric(data.count.formatted(), "dictados")
            metric(data.words.formatted(), "palabras")
            metric(Format.latency(data.stats.medianMs), "latencia mediana")
            metric(Format.latency(data.stats.p90Ms), "p90")
            if data.trend.count >= 2 {
                VStack(alignment: .trailing, spacing: 5) {
                    LatencySparkline(values: data.trend)
                        .frame(width: 128, height: 30)
                    Text(data.trend.count == 1 ? "último dictado" : "últimos \(data.trend.count) dictados")
                        .font(Theme.text(11.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.leading, 8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .card()
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
            Text(label)
                .font(Theme.text(11.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Smooth line of latencies; the latest one is the coral dot.
struct LatencySparkline: View {
    let values: [Int]

    var body: some View {
        GeometryReader { geo in
            let points = Self.points(values, in: geo.size)
            ZStack {
                Self.curve(points, closedTo: geo.size.height)
                    .fill(LinearGradient(colors: [Theme.accent.opacity(0.16), Theme.accent.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                Self.curve(points)
                    .stroke(Color.secondary.opacity(0.7),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                if let last = points.last {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 6, height: 6)
                        .position(last)
                }
            }
        }
    }

    /// Lower latency is better, so it is drawn higher.
    static func points(_ values: [Int], in size: CGSize) -> [CGPoint] {
        guard values.count > 1, let lo = values.min(), let hi = values.max() else { return [] }
        let range = max(Double(hi - lo), 1)
        let inset: CGFloat = 4
        return values.enumerated().map { index, value in
            let x = inset + (size.width - inset * 2) * CGFloat(index) / CGFloat(values.count - 1)
            let y = inset + (size.height - inset * 2) * CGFloat(Double(value - lo) / range)
            return CGPoint(x: x, y: y)
        }
    }

    static func curve(_ points: [CGPoint], closedTo bottom: CGFloat? = nil) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for (previous, point) in zip(points, points.dropFirst()) {
                let midX = (previous.x + point.x) / 2
                path.addCurve(to: point,
                              control1: CGPoint(x: midX, y: previous.y),
                              control2: CGPoint(x: midX, y: point.y))
            }
            if let bottom, let last = points.last {
                path.addLine(to: CGPoint(x: last.x, y: bottom))
                path.addLine(to: CGPoint(x: first.x, y: bottom))
                path.closeSubpath()
            }
        }
    }
}

struct HistoryRow: View {
    let item: Dictation
    var copied = false
    var onCopy: () -> Void = {}
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AppBadge(bundleID: item.appBundleID, name: item.appName)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.text)
                    .font(Theme.text(13.5))
                    .lineSpacing(2.5)
                    .lineLimit(6)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text(meta)
                    .font(Theme.text(11.5))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 10)

            // The time, or the copy button while the pointer is on the row.
            ZStack(alignment: .topTrailing) {
                Text(item.createdAt, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute())
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .opacity(hovering || copied ? 0 : 1)
                if hovering || copied {
                    Button(action: onCopy) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundStyle(copied ? Color.green : Color.secondary)
                            .frame(width: 24, height: 22)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.borderless)
                    .help("Copiar")
                    .transition(.opacity)
                }
            }
            .frame(width: 40, alignment: .topTrailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(hovering ? Theme.hover : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }

    private var meta: String {
        var parts: [String] = []
        if let app = item.appName { parts.append(app) }
        if let language = item.language { parts.append(Format.languageName(language)) }
        parts.append("\(Int(item.audioSeconds.rounded())) s de audio")
        parts.append("transcrito en \(Format.latency(item.latencyMs))")
        return parts.joined(separator: "  ·  ")
    }
}

/// Icon of the app the text was pasted into; a letter if it is not installed.
struct AppBadge: View {
    let bundleID: String?
    let name: String?

    var body: some View {
        if let icon = AppIcons.icon(bundleID: bundleID) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 26, height: 26)
        } else {
            Text(name?.first.map { String($0).uppercased() } ?? "·")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.hover))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.hairline))
                .frame(width: 26, height: 26)
        }
    }
}

enum HistoryGrouping {
    struct Group { let day: Date; let items: [Dictation] }

    /// Items are already newest first; keeps that order inside each day.
    static func byDay(_ items: [Dictation], calendar: Calendar = .current) -> [Group] {
        var groups: [Group] = []
        for item in items {
            let day = calendar.startOfDay(for: item.createdAt)
            if let last = groups.last, last.day == day {
                groups[groups.count - 1] = Group(day: day, items: last.items + [item])
            } else {
                groups.append(Group(day: day, items: [item]))
            }
        }
        return groups
    }

    static func title(for day: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Hoy" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) { return "Ayer" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

enum Format {
    /// 620 → "620 ms"; 1240 → "1,2 s" (decimal separator from the user's locale).
    static func latency(_ ms: Int) -> String {
        if ms < 1000 { return "\(ms) ms" }
        return (Double(ms) / 1000).formatted(.number.precision(.fractionLength(1))) + " s"
    }

    static func languageName(_ code: String) -> String {
        switch code {
        case "es": return "castellano"
        case "ca": return "catalán"
        case "en": return "inglés"
        default: return Locale.current.localizedString(forLanguageCode: code) ?? code
        }
    }
}
