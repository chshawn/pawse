import SwiftUI

struct CoachFeedbackView: View {
    @Bindable var viewModel: RunReviewViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Run Summary Card
                CoachCard(title: "Run Summary", systemImage: "flag.checkered") {
                    Text(viewModel.run.runSummary)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }

                if let coaching = viewModel.run.coaching {
                    // Top Improvements (actionable with timestamp chips)
                    if !coaching.topImprovements.isEmpty {
                        CoachCard(title: "Top Improvements", systemImage: "arrow.up.right.circle.fill", accent: .orange) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(coaching.topImprovements) { point in
                                    TimestampedPointRow(point: point) {
                                        viewModel.jumpToTimestamp(point.timestampSec)
                                    }
                                }
                            }
                        }
                    }

                    // Strengths
                    if !coaching.strengths.isEmpty {
                        CoachCard(title: "Strengths", systemImage: "star.fill", accent: .green) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(coaching.strengths) { point in
                                    TimestampedPointRow(point: point) {
                                        viewModel.jumpToTimestamp(point.timestampSec)
                                    }
                                }
                            }
                        }
                    }

                    // Handling Mechanics
                    CoachCard(title: "Cross & Handling Mechanics", systemImage: "figure.run") {
                        Text(coaching.crossMechanics)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }

                    // Verbal vs Physical Cue Timing (Audio)
                    CoachCard(title: "Cue Timing & Audio Sync", systemImage: "waveform") {
                        Text(coaching.cueTimingAndAudio)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }

                    // Course Line Efficiency
                    CoachCard(title: "Course Line Efficiency", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                        Text(coaching.courseLineEfficiency)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                } else {
                    ContentUnavailableView(
                        "No Coaching Notes",
                        systemImage: "text.bubble",
                        description: Text("Coaching feedback is not available for this run.")
                    )
                }
            }
            .padding(14)
        }
        .background(Color(.systemGroupedBackground))
    }
}

private struct CoachCard<Content: View>: View {
    let title: String
    let systemImage: String
    var accent: Color = .accentColor
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(accent)

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct TimestampedPointRow: View {
    let point: TimestampedPoint
    let onJump: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Text(point.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Button(action: onJump) {
                    Label(TimeFormatting.formatSeconds(point.timestampSec), systemImage: "play.fill")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }

            Text(point.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}
