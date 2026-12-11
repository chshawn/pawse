import SwiftUI

struct AnalysisProgressView: View {
    @Bindable var viewModel: NewRunViewModel
    let onRetry: () -> Void
    let onBack: () -> Void

    private let displayStages: [AnalysisPipelineStage] = [
        .compressing,
        .uploading,
        .indexing,
        .analyzing
    ]

    var body: some View {
        VStack(spacing: 24) {
            if let error = viewModel.errorMessage {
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
                if !viewModel.statusMessage.isEmpty {
                    Text("Stage: \(viewModel.statusMessage)")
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
        VStack(spacing: 22) {
            // Header + Live Elapsed Timer
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.large)
                    .padding(.top, 12)

                Text("Analyzing Run")
                    .font(.title2.bold())

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = max(0, Int(context.date.timeIntervalSince(viewModel.analysisStartTime ?? context.date)))
                    HStack(spacing: 8) {
                        Label(formatElapsed(elapsed), systemImage: "clock")
                        Text("•")
                        Text(viewModel.activeModelName)
                        Text("•")
                        Text("\(viewModel.activeFPS) FPS")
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

            // Screen Awake / Background Info Banner
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(.orange)
                    .font(.subheadline)
                Text("Screen stays awake while analyzing so iOS won't interrupt the run. Typical runs take 30–90 seconds.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    @ViewBuilder
    private func stageRow(for stage: AnalysisPipelineStage) -> some View {
        let isCompleted = viewModel.pipelineStage.rawValue > stage.rawValue
        let isActive = viewModel.pipelineStage == stage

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
                if !viewModel.statusMessage.isEmpty {
                    Text(viewModel.statusMessage)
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
            return viewModel.compressionProgress
        case .uploading:
            return viewModel.uploadProgress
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
