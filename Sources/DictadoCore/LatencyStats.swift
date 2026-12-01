import Foundation

/// Summary of measured latencies, shown in the history window and used in the README.
public struct LatencyStats: Equatable, Sendable {
    public var count: Int
    public var medianMs: Int
    public var p90Ms: Int

    public init(latencies: [Int]) {
        let sorted = latencies.sorted()
        count = sorted.count
        medianMs = Self.percentile(sorted, 0.5)
        p90Ms = Self.percentile(sorted, 0.9)
    }

    /// Nearest-rank percentile on an already sorted array.
    static func percentile(_ sorted: [Int], _ p: Double) -> Int {
        guard !sorted.isEmpty else { return 0 }
        let rank = Int((p * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }
}
