import SwiftUI

struct RunRowView: View {
    let run: AgilityRun

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(run.title)
                            .font(.headline)
                            .lineLimit(1)

                        if run.isMockRun {
                            Text("MOCK")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.purple.opacity(0.16), in: Capsule())
                                .foregroundStyle(.purple)
                        }
                    }

                    Text(run.rulesetSnapshot)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(run.createdAt, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !run.runSummary.isEmpty {
                Text(run.runSummary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            // Traffic-light summary pills
            HStack(spacing: 8) {
                StatusCountPill(color: .green, count: run.greenCount, label: "Clean")
                StatusCountPill(color: .orange, count: run.orangeCount, label: "Fault?")
                StatusCountPill(color: .red, count: run.redCount, label: "Miss")

                Spacer()

                Text("\(Int(run.fpsUsed)) FPS")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct StatusCountPill: View {
    let color: Color
    let count: Int
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(count)")
                .font(.caption.bold().monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12), in: Capsule())
    }
}
