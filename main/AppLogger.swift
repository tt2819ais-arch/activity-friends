// AppLogger.swift
// Centralised logging. Writes to a ring buffer + a file inside the App Group
// container so logs survive across launches and the user can read them from
// the Settings → "Логи" screen.
//
// Usage:
//   Log.info("home", "tapped activity \(id)")
//   Log.error("auth", "sign-up failed", error: err)
//
// Log levels: debug, info, warn, error.
// Categories are free-form strings ("auth", "widget", "health", ...).

import Foundation
import Combine
import os

enum LogLevel: Int, Codable, CaseIterable, Comparable {
    case debug = 0, info = 1, warn = 2, error = 3

    var label: String {
        switch self {
        case .debug: return "DEBUG"
        case .info:  return "INFO"
        case .warn:  return "WARN"
        case .error: return "ERROR"
        }
    }
    var emoji: String {
        switch self {
        case .debug: return "·"
        case .info:  return "ℹ"
        case .warn:  return "⚠"
        case .error: return "❌"
        }
    }
    static func < (lhs: LogLevel, rhs: LogLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct LogEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var level: LogLevel
    var category: String
    var message: String
    var details: String?

    var formattedTime: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: date)
    }
    var fullLine: String {
        let det = details.map { "\n  \($0)" } ?? ""
        return "[\(formattedTime)] \(level.label) \(category) — \(message)\(det)"
    }
}

@MainActor
final class AppLogger: ObservableObject {
    static let shared = AppLogger()

    /// Maximum entries kept in memory (and in the persisted file).
    private let maxEntries = 500

    @Published private(set) var entries: [LogEntry] = []

    private let osLog = os.Logger(subsystem: "com.activityfriends.app", category: "general")
    private let fileURL: URL?

    init() {
        // Place the log file inside the App Group container so it works across
        // app launches and is accessible from Settings.
        let fm = FileManager.default
        if let dir = fm.containerURL(forSecurityApplicationGroupIdentifier: SharedStorage.appGroupId) {
            self.fileURL = dir.appendingPathComponent("activity-friends.log")
        } else if let dir = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            self.fileURL = dir.appendingPathComponent("activity-friends.log")
        } else {
            self.fileURL = nil
        }
        loadFromDisk()
    }

    // MARK: Public API

    func log(_ level: LogLevel, _ category: String, _ message: String, details: String? = nil) {
        let e = LogEntry(date: Date(), level: level, category: category, message: message, details: details)
        appendEntry(e)
    }

    func debug(_ category: String, _ msg: String, details: String? = nil) { log(.debug, category, msg, details: details) }
    func info(_ category: String, _ msg: String, details: String? = nil)  { log(.info, category, msg, details: details) }
    func warn(_ category: String, _ msg: String, details: String? = nil)  { log(.warn, category, msg, details: details) }
    func error(_ category: String, _ msg: String, error: Error? = nil, details: String? = nil) {
        var det = details
        if let err = error {
            let ns = err as NSError
            let extra = "domain=\(ns.domain) code=\(ns.code) info=\(ns.userInfo)"
            det = (det.map { $0 + "\n" } ?? "") + extra
        }
        log(.error, category, msg, details: det)
    }

    func clear() {
        entries.removeAll()
        try? FileManager.default.removeItem(at: fileURL ?? URL(fileURLWithPath: "/dev/null"))
        info("logger", "Logs cleared")
    }

    func exportText() -> String {
        entries.map { $0.fullLine }.joined(separator: "\n")
    }

    // MARK: Internals

    private func appendEntry(_ e: LogEntry) {
        entries.append(e)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        // Mirror to OS log for Console.app debugging.
        switch e.level {
        case .debug: osLog.debug("[\(e.category, privacy: .public)] \(e.message, privacy: .public)")
        case .info:  osLog.info("[\(e.category, privacy: .public)] \(e.message, privacy: .public)")
        case .warn:  osLog.warning("[\(e.category, privacy: .public)] \(e.message, privacy: .public)")
        case .error: osLog.error("[\(e.category, privacy: .public)] \(e.message, privacy: .public)")
        }
        persistToDiskAsync()
    }

    private func loadFromDisk() {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let stored = try? JSONDecoder().decode([LogEntry].self, from: data) else { return }
        // Keep last `maxEntries` after restoring.
        let trimmed = stored.suffix(maxEntries)
        entries = Array(trimmed)
    }

    private var persistTask: Task<Void, Never>?
    private func persistToDiskAsync() {
        // Debounce — write at most every 800 ms.
        persistTask?.cancel()
        let snapshot = entries
        persistTask = Task.detached(priority: .background) { [fileURL] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled, let url = fileURL else { return }
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}

/// Global shorthand. Always called from the main actor since the singleton is.
@MainActor
enum Log {
    static func debug(_ category: String, _ message: String, details: String? = nil) {
        AppLogger.shared.debug(category, message, details: details)
    }
    static func info(_ category: String, _ message: String, details: String? = nil) {
        AppLogger.shared.info(category, message, details: details)
    }
    static func warn(_ category: String, _ message: String, details: String? = nil) {
        AppLogger.shared.warn(category, message, details: details)
    }
    static func error(_ category: String, _ message: String, error: Error? = nil, details: String? = nil) {
        AppLogger.shared.error(category, message, error: error, details: details)
    }
}
