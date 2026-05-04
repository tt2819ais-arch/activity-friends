// HealthKitManager.swift
// Reads daily step count from HealthKit. Falls back gracefully if unavailable.
//
// IMPORTANT: HKHealthStore.authorizationStatus(for:) ONLY reflects WRITE
// permission for privacy reasons. For read-only types it always returns
// .sharingDenied even when the user granted read access. So we determine
// availability by actually attempting the query — if it succeeds (even with
// 0 samples) we treat it as available; the only real "denied" state is when
// `getRequestStatusForAuthorization` reports `.shouldRequest` after we asked.

import Foundation
import HealthKit

final class HealthKitManager {
    static let shared = HealthKitManager()

    let store = HKHealthStore()
    private let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount)!

    enum AuthState { case notDetermined, authorized, denied, unavailable }

    /// We track our own state because HK doesn't tell us if reads are allowed.
    private(set) var authState: AuthState = .notDetermined

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Ask the user once. After this call we attempt a query; if it returns
    /// any number (including 0) without error, we consider HK "authorized".
    func requestAuthorization() async {
        guard isAvailable else {
            authState = .unavailable
            await MainActor.run {
                Log.warn("health", "HealthKit data not available on this device")
            }
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: [stepType])
            await MainActor.run {
                Log.info("health", "Authorization request returned without error")
            }
        } catch {
            authState = .denied
            await MainActor.run {
                Log.error("health", "requestAuthorization failed", error: error)
            }
            return
        }

        // Probe with a tiny query — if it works we mark authorized.
        let probed = await probeReadAccess()
        authState = probed ? .authorized : .denied
        await MainActor.run {
            Log.info("health", "Probe result: \(probed ? "AUTHORIZED" : "DENIED")")
        }
    }

    /// Try a small query; returns true if no auth error.
    private func probeReadAccess() async -> Bool {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, _, error in
                if let err = error as NSError? {
                    // 5 = HKErrorAuthorizationDenied, 4 = NotAuthorized.
                    if err.code == 5 || err.code == 4 {
                        cont.resume(returning: false); return
                    }
                }
                cont.resume(returning: true)
            }
            store.execute(q)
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
            let q = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { [weak self] _, stats, error in
                if let err = error {
                    Task { @MainActor in
                        Log.error("health", "Step query failed", error: err)
                    }
                    let ns = err as NSError
                    if ns.code == 5 || ns.code == 4 {
                        self?.authState = .denied
                    }
                    cont.resume(returning: 0); return
                }
                let qty = stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                let v = Int(qty)
                Task { @MainActor in
                    Log.debug("health", "todaySteps -> \(v)")
                }
                cont.resume(returning: v)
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
