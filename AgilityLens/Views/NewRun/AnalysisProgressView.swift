import SwiftUI

struct AnalysisProgressView: View {
    @Bindable var analysisManager: ActiveAnalysisManager
    let onRetry: () -> Void
    let onBack: () -> Void
    let onRunInBackground: () -> Void

    private let displayStages: [AnalysisPipelineStage] = [
        .compressing,
        .uploading,
        .indexing,
        .analyzing
    ]

    var body: some View {
        VStack(spacing: 24) {
            if let error = analysisManager.errorMessage {
                Spacer()
                errorView(error: error)
                Spacer()
            } else {
                activeProgressView
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorView(error: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.red)

            VStack(spacing: 8) {
                Text("Analysis Failed")
                    .font(.title2.bold())
                if !analysisManager.statusMessage.isEmpty {
                    Text("Stage: \(analysisManager.statusMessage)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text(error)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }

            HStack(spacing: 12) {
                Button("Back", action: onBack)
                    .buttonStyle(.bordered)
                Button("Retry", action: onRetry)
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var activeProgressView: some View {
        VStack(spacing: 20) {
            // Header + Live Elapsed Timer
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.large)
                    .padding(.top, 8)

                Text(analysisManager.activeJobTitle.isEmpty ? "Analyzing Run" : analysisManager.activeJobTitle)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = max(0, Int(context.date.timeIntervalSince(analysisManager.startTime ?? context.date)))
                    HStack(spacing: 8) {
                        Label(formatElapsed(elapsed), systemImage: "clock")
                        Text("•")
                        Text(analysisManager.activeModelName)
                        Text("•")
                        Text("\(analysisManager.activeFPS) FPS")
                    }
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.secondary)
                }
            }

            // 4-Stage Pipeline Checklist
            VStack(alignment: .leading, spacing: 14) {
                ForEach(displayStages, id: \.rawValue) { stage in
                    stageRow(for: stage)
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

            Spacer()

            // Background-capable info banner + Continue in Background button
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.open.display")
                        .foregroundStyle(.tint)
                        .font(.subheadline)
                    Text("Upload and AI analysis run in the background — you can safely switch apps or lock your iPhone once compression finishes. We'll notify you when it's ready.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                Button(action: onRunInBackground) {
                    Label("Continue in Background", systemImage: "arrow.down.right.and.arrow.up.left")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    @ViewBuilder
    private func stageRow(for stage: AnalysisPipelineStage) -> some View {
        let isCompleted = analysisManager.pipelineStage.rawValue > stage.rawValue
        let isActive = analysisManager.pipelineStage == stage

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Group {
                    if isCompleted {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else if isActive {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "circle")
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(width: 22, height: 22)

                Text(stage.title)
                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(isCompleted || isActive ? .primary : .secondary)

                Spacer()

                if isCompleted {
                    Text("Done")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                } else if isActive, let pct = activePercentage(for: stage) {
                    Text("\(Int(pct * 100))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }

            if isActive {
                if !analysisManager.statusMessage.isEmpty {
                    Text(analysisManager.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 32)
                }

                if let pct = activePercentage(for: stage) {
                    ProgressView(value: pct)
                        .progressViewStyle(.linear)
                        .padding(.leading, 32)
                }
            }
        }
    }

    private func activePercentage(for stage: AnalysisPipelineStage) -> Double? {
        switch stage {
        case .compressing:
            return analysisManager.compressionProgress
        case .uploading:
            return analysisManager.uploadProgress
        default:
            return nil
        }
    }

    private func formatElapsed(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
