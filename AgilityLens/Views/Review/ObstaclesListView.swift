import SwiftData
import SwiftUI

struct ObstaclesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var viewModel: RunReviewViewModel

    var body: some View {
        let obstacles = viewModel.run.sortedObstacles

        if obstacles.isEmpty {
            ContentUnavailableView(
                "No Obstacles Recorded",
                systemImage: "list.bullet.rectangle",
                description: Text("No obstacle breakdown was returned for this run.")
            )
        } else {
            List {
                Section {
                    ForEach(obstacles) { obstacle in
                        ObstacleRowView(
                            obstacle: obstacle,
                            isSelected: viewModel.selectedObstacleID == obstacle.id,
                            onSelectRow: {
                                viewModel.jumpToObstacle(obstacle)
                            },
                            onCycleStatus: {
                                obstacle.cycleOverride()
                                try? modelContext.save()
                            }
                        )
                    }
                } header: {
                    HStack {
                        Text("Tap a row for 0.25x slow-mo review")
                        Spacer()
                        Text("Tap badge to override")
                    }
                    .font(.caption2)
                    .textCase(nil)
                }
            }
            .listStyle(.plain)
        }
    }
}

private struct ObstacleRowView: View {
    let obstacle: ObstacleResult
    let isSelected: Bool
    let onSelectRow: () -> Void
    let onCycleStatus: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Tappable Traffic-Light Badge (cycles local override)
            Button(action: onCycleStatus) {
                VStack(spacing: 3) {
                    ZStack {
                        Circle()
                            .fill(obstacle.effectiveStatus.color.opacity(0.18))
                            .frame(width: 40, height: 40)
                        Circle()
                            .fill(obstacle.effectiveStatus.color)
                            .frame(width: 28, height: 28)
                        Text("\(obstacle.sequenceNumber)")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(.white)
                    }

                    if obstacle.isOverridden {
                        Text("Edited")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.tint)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Obstacle \(obstacle.sequenceNumber) status \(obstacle.effectiveStatus.label). Tap to override.")

            // Main row content (tapping seeks video to startSec - 1.0 at 0.25x)
            Button(action: onSelectRow) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(obstacle.obstacleType)
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Spacer()

                        Text("\(TimeFormatting.formatSeconds(obstacle.startSec))–\(TimeFormatting.formatSeconds(obstacle.endSec))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 6) {
                        Label(obstacle.effectiveStatus.shortLabel, systemImage: obstacle.effectiveStatus.systemImage)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(obstacle.effectiveStatus.color)

                        Text("•")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        Text("\(obstacle.confidence.label) conf.")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(obstacle.confidence.color)
                    }

                    if let fault = obstacle.faultDetail, !fault.isEmpty {
                        Text(fault)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(obstacle.effectiveStatus == .red ? .red : .orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !obstacle.handlingNote.isEmpty {
                        Text(obstacle.handlingNote)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
    }
}
