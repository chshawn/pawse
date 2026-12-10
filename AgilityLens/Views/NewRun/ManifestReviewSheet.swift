import SwiftUI

struct ManifestReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var items: [CourseManifestItem]

    @State private var editMode: EditMode = .inactive

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach($items) { $item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 10) {
                                Text("#\(item.number)")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.tint)
                                    .frame(width: 34, alignment: .leading)

                                TextField("Obstacle type (e.g. Wing Jump)", text: $item.obstacleType)
                                    .font(.headline)
                            }

                            TextField("Optional note (e.g. Backside, Wrap left)", text: $item.notes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        items.remove(atOffsets: offsets)
                        renumberItems()
                    }
                    .onMove { source, destination in
                        items.move(fromOffsets: source, toOffset: destination)
                        renumberItems()
                    }
                } header: {
                    Text("Verified Obstacle Sequence (\(items.count))")
                } footer: {
                    Text("Fix any misread obstacle types, tap Edit to reorder, or add/delete obstacles before running video analysis.")
                }

                Section {
                    Button {
                        let nextNum = (items.last?.number ?? 0) + 1
                        items.append(CourseManifestItem(number: nextNum, obstacleType: "Wing Jump", notes: ""))
                    } label: {
                        Label("Add Obstacle", systemImage: "plus.circle")
                    }
                }
            }
            .environment(\.editMode, $editMode)
            .navigationTitle("Review Course Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(editMode == .active ? "Done Reordering" : "Reorder") {
                        withAnimation {
                            editMode = (editMode == .active) ? .inactive : .active
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirm") {
                        renumberItems()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func renumberItems() {
        for idx in items.indices {
            items[idx].number = idx + 1
        }
    }
}
