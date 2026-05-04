// HealthKitManager.swift
// Reads daily step count from HealthKit. Falls back gracefully if unavailable.

import Foundation
import HealthKit

final class HealthKitManager {
    static let shared = HealthKitManager()

    let store = HKHealthStore()
    private let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!

    enum AuthState { case notDetermined, authorized, denied, unavailable }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    var authState: AuthState {
        guard isAvailable else { return .unavailable }
        switch store.authorizationStatus(for: stepType) {
        case .notDetermined: return .notDetermined
        case .sharingDenied: return .denied
        case .sharingAuthorized: return .authorized
        @unknown default: return .notDetermined
        }
    }

    func requestAuthorization() async {
        guard isAvailable else { return }
        do {
            try await store.requestAuthorization(toShare: [], read: [stepType])
        } catch {
            print("HealthKit auth error: \(error)")
        }
    }

    /// Steps from start-of-day in the given timezone until now.
    func todaySteps(timezone: TimeZone = .current) async -> Int {
        guard isAvailable else { return 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timezone
        let start = cal.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)

        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: stepType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                let qty = stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                cont.resume(returning: Int(qty))
            }
            store.execute(q)
        }
    }

    /// Steps for each of the last `days` days, oldest first.
    func dailyStepsLast(days: Int, timezone: TimeZone = .current) async -> [(date: Date, steps: Int)] {
        guard isAvailable else { return [] }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timezone
        let end = cal.startOfDay(for: Date()).addingTimeInterval(86400) // exclusive
        guard let start = cal.date(byAdding: .day, value: -days, to: end) else { return [] }
        var interval = DateComponents()
        interval.day = 1
        let q = HKStatisticsCollectionQuery(quantityType: stepType,
                                            quantitySamplePredicate: nil,
                                            options: .cumulativeSum,
                                            anchorDate: cal.startOfDay(for: start),
                                            intervalComponents: interval)
        return await withCheckedContinuation { cont in
            q.initialResultsHandler = { _, results, _ in
                var out: [(Date, Int)] = []
                results?.enumerateStatistics(from: start, to: end) { stat, _ in
                    let v = Int(stat.sumQuantity()?.doubleValue(for: .count()) ?? 0)
                    out.append((stat.startDate, v))
                }
                cont.resume(returning: out)
            }
            store.execute(q)
        }
    }
}
