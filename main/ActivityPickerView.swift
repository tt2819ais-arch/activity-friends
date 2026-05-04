// ActivityPickerView.swift
// Modal sheet for picking the current activity (alternative to inline grid).

import SwiftUI

struct ActivityPickerView: View {
    @EnvironmentObject var state: AppState
    @Binding var isPresented: Bool

    let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Activities.all) { a in
                        ActivityChip(emoji: a.emoji, name: a.localizedName,
                                     isSelected: state.me?.currentActivityId == a.id) {
                            Task {
                                await state.setActivity(a.id)
                                isPresented = false
                            }
                        }
                    }
                    ForEach(state.me?.customActivities ?? []) { c in
                        ActivityChip(emoji: c.emoji, name: c.name,
                                     isSelected: state.me?.currentActivityId == c.id) {
                            Task {
                                await state.setActivity(c.id, customName: c.name)
                                isPresented = false
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle(tr("home.pickActivity"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("common.cancel")) { isPresented = false }
                }
            }
        }
    }
}
