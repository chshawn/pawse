import SwiftUI

struct AnalysisProgressView: View {
    @Bindable var viewModel: NewRunViewModel
    let onRetry: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            if let error = viewModel.errorMessage {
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
                        .padding(.horizontal, 24)
                }

                HStack(spacing: 12) {
                    Button("Back", action: onBack)
                        .buttonStyle(.bordered)
                    Button("Retry", action: onRetry)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView()
                    .controlSize(.large)

                VStack(spacing: 8) {
                    Text("Analyzing Run")
                        .font(.title2.bold())
                    Text(viewModel.statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                if viewModel.uploadProgress > 0 && viewModel.uploadProgress < 1.0 {
                    VStack(spacing: 6) {
                        ProgressView(value: viewModel.uploadProgress)
                            .progressViewStyle(.linear)
                            .padding(.horizontal, 36)
                        Text("Uploading: \(Int(viewModel.uploadProgress * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
