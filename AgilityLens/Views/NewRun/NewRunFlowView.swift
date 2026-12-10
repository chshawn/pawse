import PhotosUI
import SwiftData
import SwiftUI

struct NewRunFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var viewModel = NewRunViewModel()
    let onRunCreated: (AgilityRun) -> Void

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.step {
                case .courseMap:
                    courseMapStepView
                case .videoSelection:
                    videoSelectionStepView
                case .analyzing:
                    AnalysisProgressView(
                        viewModel: viewModel,
                        onRetry: {
                            Task { await runAnalysis() }
                        },
                        onBack: {
                            viewModel.errorMessage = nil
                            viewModel.step = .videoSelection
                        }
                    )
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !viewModel.isProcessing {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .sheet(isPresented: $viewModel.showManifestReviewSheet) {
                ManifestReviewSheet(items: $viewModel.extractedManifest)
            }
        }
        .interactiveDismissDisabled(viewModel.isProcessing)
    }

    private var navigationTitle: String {
        switch viewModel.step {
        case .courseMap: return "Step 1: Course Map"
        case .videoSelection: return "Step 2: Run Video"
        case .analyzing: return "Step 3: Analysis"
        }
    }

    // MARK: - Step A: Optional Course Map

    private var courseMapStepView: some View {
        Form {
            if !viewModel.hasAPIKey {
                Section {
                    Label(
                        "No Gemini API key found in Settings. Add your key in the Settings tab before running live analysis.",
                        systemImage: "key.slash.fill"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                }
            }

            Section {
                TextField("Run Title (optional, e.g. Sunday JWW)", text: $viewModel.runTitle)
            } header: {
                Text("Run Info")
            }

            Section {
                PhotosPicker(
                    selection: $viewModel.selectedMapPhotoItem,
                    matching: .images
                ) {
                    Label(
                        viewModel.mapPreviewImage == nil ? "Select Course Map Photo" : "Replace Course Map Photo",
                        systemImage: "map.fill"
                    )
                }
                .onChange(of: viewModel.selectedMapPhotoItem) { _, _ in
                    Task { await viewModel.handleMapPhotoSelection() }
                }

                if let preview = viewModel.mapPreviewImage {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .frame(maxWidth: .infinity)

                    Picker("Camera Position on Map", selection: $viewModel.cameraViewpoint) {
                        ForEach(CameraViewpoint.allCases) { viewpoint in
                            Text(viewpoint.rawValue).tag(viewpoint)
                        }
                    }
                }

                if viewModel.isExtractingMap {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Reading obstacle numbers with Gemini...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if !viewModel.extractedManifest.isEmpty {
                    Button {
                        viewModel.showManifestReviewSheet = true
                    } label: {
                        HStack {
                            Label("Review Extracted Obstacles (\(viewModel.extractedManifest.count))", systemImage: "checklist")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                if viewModel.mapPreviewImage != nil {
                    Button("Remove Course Map", role: .destructive) {
                        viewModel.clearCourseMap()
                    }
                }
            } header: {
                Text("Optional Course Map (Pass 1)")
            } footer: {
                Text("Uploading a course map lets Gemini extract the exact obstacle sequence first so you can verify numbers before video analysis. You can also skip this step.")
            }

            if let error = viewModel.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button {
                    viewModel.errorMessage = nil
                    viewModel.step = .videoSelection
                } label: {
                    Text(viewModel.mapPreviewImage == nil ? "Skip Map & Pick Video" : "Continue to Run Video")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isExtractingMap)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
    }

    // MARK: - Step B: Video Selection

    private var videoSelectionStepView: some View {
        let profile = HandlerProfile.load()

        return Form {
            Section {
                PhotosPicker(
                    selection: $viewModel.selectedVideoItem,
                    matching: .videos
                ) {
                    Label(
                        viewModel.sourceVideoURL == nil ? "Select Run Video" : "Choose Different Video",
                        systemImage: "video.fill"
                    )
                }
                .onChange(of: viewModel.selectedVideoItem) { _, _ in
                    Task { await viewModel.handleVideoSelection() }
                }

                if viewModel.isLoadingVideoItem {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Importing video from Photos...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if let videoURL = viewModel.sourceVideoURL {
                    Label("Video ready: \(videoURL.lastPathComponent)", systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                }
            } header: {
                Text("Run Video")
            } footer: {
                Text("Videos are downscaled locally to max 1080p H.264/MP4 while preserving the original audio track for bar-drop and verbal-cue analysis.")
            }

            Section("Analysis Configuration") {
                LabeledContent("Model", value: profile.selectedModel.rawValue)
                LabeledContent("Sampling Rate", value: "\(Int(profile.videoFPS)) FPS")
                LabeledContent("Ruleset", value: profile.ruleset.rawValue)
                LabeledContent("Contacts", value: profile.contactCriteria.rawValue)
                LabeledContent(
                    "Course Manifest",
                    value: viewModel.extractedManifest.isEmpty
                        ? "Auto-detect from video"
                        : "\(viewModel.extractedManifest.count) verified obstacles"
                )
            }

            if let error = viewModel.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button {
                    Task { await runAnalysis() }
                } label: {
                    Label("Analyze Run with Gemini", systemImage: "sparkles")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.sourceVideoURL == nil || viewModel.isLoadingVideoItem || !viewModel.hasAPIKey)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Button("Back to Course Map") {
                    viewModel.step = .courseMap
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
    }

    private func runAnalysis() async {
        if let createdRun = await viewModel.startFullAnalysis(context: modelContext) {
            onRunCreated(createdRun)
        }
    }
}
