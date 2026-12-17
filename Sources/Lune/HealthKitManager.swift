import HealthKit
import SwiftUI

// Reads menstrual cycle data from HealthKit and derives:
//   • currentDay  — 1-indexed day within the active cycle
//   • cycleLength — averaged over up to 6 recent cycles (default 28 if insufficient data)
//   • history     — those cycle lengths and recent period lengths, for Settings

/// Recent cycles from Apple Health, newest first. Empty until there's enough flow data.
struct CycleHistory: Equatable {
    var lengths: [Int]          // completed cycles, start to next start, in days
    var periodLengths: [Int]    // days of flow in each recent period

    static let empty = CycleHistory(lengths: [], periodLengths: [])

    var averagePeriod: Int? {
        periodLengths.isEmpty ? nil
            : Int((Double(periodLengths.reduce(0, +)) / Double(periodLengths.count)).rounded())
    }
    /// Within 7 days shortest to longest counts as regular.
    var isRegular: Bool { (lengths.max() ?? 0) - (lengths.min() ?? 0) <= 7 }
}
@MainActor
class HealthKitManager: ObservableObject {
    static let shared = HealthKitManager()

    private let store = HKHealthStore()
    private let flowType = HKCategoryType.categoryType(forIdentifier: .menstrualFlow)!

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: - Authorization
    func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await store.requestAuthorization(toShare: [], read: [flowType])
    }

    // MARK: - Fetch cycle state
    func fetchCycleData() async -> (currentDay: Int, cycleLength: Int, history: CycleHistory) {
        guard isAvailable else { return (19, 28, .empty) }

        let samples = await queryFlowSamples(limit: 400)
        let periods = findPeriods(from: samples)
        guard let latest = periods.first else { return (1, 28, .empty) }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let daysSince = calendar.dateComponents([.day], from: latest.start, to: today).day ?? 0
        let currentDay = max(1, daysSince + 1)

        // Completed cycles, newest first: from one period's start to the next one's.
        var lengths: [Int] = []
        for i in 0 ..< max(periods.count - 1, 0) {
            let len = calendar.dateComponents([.day], from: periods[i + 1].start, to: periods[i].start).day ?? 0
            if (21 ... 40).contains(len) { lengths.append(len) }
            if lengths.count == 6 { break }
        }
        // Skip a period that may still be going, so it doesn't pull the average down.
        let finished = currentDay <= 7 ? Array(periods.dropFirst()) : periods
        let periodLengths = finished.prefix(6).map {
            (calendar.dateComponents([.day], from: $0.start, to: $0.end).day ?? 0) + 1
        }

        var cycleLength = 28
        if !lengths.isEmpty {
            cycleLength = Int((Double(lengths.reduce(0, +)) / Double(lengths.count)).rounded())
        }
        let history = CycleHistory(lengths: lengths, periodLengths: Array(periodLengths))
        return (min(currentDay, cycleLength), cycleLength, history)
    }

    // MARK: - Private helpers

    private func queryFlowSamples(limit: Int) async -> [HKCategorySample] {
        await withCheckedContinuation { cont in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let query = HKSampleQuery(
                sampleType: flowType,
                predicate: nil,
                limit: limit,
                sortDescriptors: [sort]
            ) { _, results, _ in
                cont.resume(returning: (results as? [HKCategorySample]) ?? [])
            }
            store.execute(query)
        }
    }

    // Groups flow samples into periods: runs of flow days with gaps of at most 2 days.
    // Newest first, each with its first and last day.
    private func findPeriods(from samples: [HKCategorySample]) -> [(start: Date, end: Date)] {
        let calendar = Calendar.current
        let flowDays = Array(Set(samples.map { calendar.startOfDay(for: $0.startDate) })).sorted(by: >)
        guard let newest = flowDays.first else { return [] }

        var periods: [(start: Date, end: Date)] = []
        var end = newest, start = newest
        for day in flowDays.dropFirst() {
            let gap = calendar.dateComponents([.day], from: day, to: start).day ?? 0
            if gap <= 2 {
                start = day
            } else {
                periods.append((start, end))
                start = day
                end = day
            }
        }
        periods.append((start, end))
        return periods
    }

}
