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
                            onSetStatus: { newStatus in
                                obstacle.setOverride(newStatus)
                                try? modelContext.save()
                            },
                            onResetOverride: {
                                obstacle.resetOverride()
                                try? modelContext.save()
                            }
                        )
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if obstacle.effectiveStatus != .green {
                                Button {
                                    obstacle.setOverride(.green)
                                    try? modelContext.save()
                                } label: {
                                    Label("Mark Good", systemImage: "checkmark.circle.fill")
                                }
                                .tint(.green)
                            }
                        }
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            MiniScorePill(color: .green, count: viewModel.run.greenCount, label: "Clean")
                            MiniScorePill(color: .orange, count: viewModel.run.orangeCount, label: "Fault?")
                            MiniScorePill(color: .red, count: viewModel.run.redCount, label: "Miss")
                            Spacer()
                        }

                        Text("Tap a row for 0.25x slow-mo • Tap badge or \"Mark Good\" to override AI")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .textCase(nil)
                    .padding(.bottom, 2)
                }
            }
            .listStyle(.plain)
        }
    }
}

private struct MiniScorePill: View {
    let color: Color
    let count: Int
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text("\(count) \(label)")
                .font(.caption2.weight(.semibold).monospacedDigit())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.14), in: Capsule())
    }
}

private struct ObstacleRowView: View {
    let obstacle: ObstacleResult
    let isSelected: Bool
    let onSelectRow: () -> Void
    let onSetStatus: (TrafficLightStatus) -> Void
    let onResetOverride: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Traffic-Light Badge Menu (explicit status picker + reset)
            Menu {
                Button {
                    onSetStatus(.green)
                } label: {
                    Label("Mark Good (Clean)", systemImage: "checkmark.circle.fill")
                }

                Button {
                    onSetStatus(.orange)
                } label: {
                    Label("Potential Fault", systemImage: "exclamationmark.triangle.fill")
                }

                Button {
                    onSetStatus(.red)
                } label: {
                    Label("Fault / Off-Course", systemImage: "xmark.octagon.fill")
                }

                if obstacle.isOverridden {
                    Divider()
                    Button(role: .destructive) {
                        onResetOverride()
                    } label: {
                        Label("Reset to AI Call (\(obstacle.aiStatus.shortLabel))", systemImage: "arrow.uturn.backward")
                    }
                }
            } label: {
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
                        Text(obstacle.effectiveStatus == .green ? "Good ✓" : "Edited")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(obstacle.effectiveStatus == .green ? .green : .accentColor)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Obstacle \(obstacle.sequenceNumber) status \(obstacle.effectiveStatus.label). Tap to change.")

            // Main row content (tapping seeks video to startSec - 1.0 at 0.25x)
            VStack(alignment: .leading, spacing: 6) {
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
                            if obstacle.isOverridden && obstacle.effectiveStatus == .green {
                                Label("Verified Good", systemImage: "checkmark.seal.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                            } else {
                                Label(obstacle.effectiveStatus.shortLabel, systemImage: obstacle.effectiveStatus.systemImage)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(obstacle.effectiveStatus.color)
                            }

                            Text("•")
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                            Text("\(obstacle.confidence.label) conf.")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(obstacle.confidence.color)
                        }

                        if let fault = obstacle.faultDetail, !fault.isEmpty {
                            if obstacle.isOverridden && obstacle.effectiveStatus == .green {
                                Text("AI flagged: \(fault)")
                                    .font(.caption)
                                    .strikethrough()
                                    .foregroundStyle(.tertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(fault)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(obstacle.effectiveStatus == .red ? .red : .orange)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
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

                // Quick one-tap human override button on any AI-flagged obstacle
                if obstacle.effectiveStatus != .green {
                    HStack(spacing: 8) {
                        Button {
                            onSetStatus(.green)
                        } label: {
                            Label("Mark Good", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.green.opacity(0.15), in: Capsule())
                                .foregroundStyle(.green)
                        }
                        .buttonStyle(.plain)

                        Spacer()
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 6)
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
    }
}
