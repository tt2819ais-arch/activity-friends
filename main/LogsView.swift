// LogsView.swift
// Settings → "Логи". Shows the in-memory ring buffer with filtering, copy
// and share actions.

import SwiftUI

struct LogsView: View {
    @ObservedObject var logger: AppLogger = .shared
    @State private var levelFilter: LogLevel? = nil
    @State private var query: String = ""

    var body: some View {
        ZStack {
            PremiumBackground()
            VStack(spacing: 12) {
                filters
                if filtered.isEmpty {
                    emptyState
                } else {
                    list
                }
                actions
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .navigationTitle(tr("logs.title"))
        .navigationBarTitleDisplayMode(.large)
    }

    private var filtered: [LogEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return logger.entries.reversed().filter { e in
            if let lvl = levelFilter, e.level != lvl { return false }
            if !q.isEmpty {
                let hay = (e.category + " " + e.message + " " + (e.details ?? "")).lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    private var filters: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.7))
                TextField(tr("logs.search"), text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.subheadline, design: .monospaced))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(label: tr("logs.filter.all"), isSelected: levelFilter == nil) { levelFilter = nil }
                    ForEach(LogLevel.allCases, id: \.self) { lvl in
                        chip(label: lvl.label, isSelected: levelFilter == lvl) { levelFilter = lvl }
                    }
                }
            }
        }
    }

    private func chip(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { Haptics.tap(); action() }) {
            Text(label)
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(
                    Capsule().fill(isSelected ? AppPalette.primary : Color.white.opacity(0.55))
                )
                .foregroundStyle(isSelected ? .white : AppPalette.ink)
        }
        .buttonStyle(.pressable)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(filtered) { e in
                    row(e)
                }
            }
        }
    }

    private func row(_ e: LogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(e.formattedTime)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.6))
                Text(e.level.label)
                    .font(.system(.caption2, design: .monospaced).weight(.heavy))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(color(for: e.level)))
                    .foregroundStyle(.white)
                Text(e.category)
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .foregroundStyle(AppPalette.secondary)
                Spacer()
            }
            Text(e.message)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(AppPalette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let d = e.details, !d.isEmpty {
                Text(d)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(AppPalette.inkSoft.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func color(for lvl: LogLevel) -> Color {
        switch lvl {
        case .debug: return AppPalette.inkSoft
        case .info:  return AppPalette.secondary
        case .warn:  return AppPalette.warning
        case .error: return AppPalette.danger
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(AppPalette.inkSoft.opacity(0.5))
            Text(tr("logs.empty"))
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .foregroundStyle(AppPalette.inkSoft)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.tap()
                UIPasteboard.general.string = logger.exportText()
            } label: {
                Label(tr("logs.copy"), systemImage: "doc.on.doc")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(AppPalette.ink)
            }
            .buttonStyle(.pressable)

            Button(role: .destructive) {
                Haptics.warning()
                logger.clear()
            } label: {
                Label(tr("logs.clear"), systemImage: "trash")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppPalette.danger.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(AppPalette.danger)
            }
            .buttonStyle(.pressable)
        }
    }
}
