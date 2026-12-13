import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct NewRunFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveAnalysisManager.self) private var analysisManager
    @Query(sort: \SavedCourse.createdAt, order: .reverse) private var savedCourses: [SavedCourse]

    @State private var viewModel = NewRunViewModel()
    @State private var showAddCourseSheet = false

    let onRunCreated: (AgilityRun) -> Void

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.step {
                case .courseAndContext:
                    courseAndContextStepView
                case .videoSelection:
                    videoSelectionStepView
                case .analyzing:
                    AnalysisProgressView(
                        analysisManager: analysisManager,
                        onRetry: {
                            analysisManager.retryLast(modelContext: modelContext) { run in
                                onRunCreated(run)
                            }
                        },
                        onBack: {
                            analysisManager.clearError()
                            viewModel.step = .videoSelection
                        },
                        onRunInBackground: {
                            dismiss()
                        }
                    )
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(viewModel.step == .analyzing && analysisManager.isRunning ? "Hide" : "Cancel") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showAddCourseSheet) {
                AddCourseSheet { savedCourse in
                    viewModel.selectCourse(savedCourse)
                }
            }
        }
    }

    private var navigationTitle: String {
        switch viewModel.step {
        case .courseAndContext: return "Step 1: Course & Context"
        case .videoSelection: return "Step 2: Run Video"
        case .analyzing: return "Step 3: Analysis"
        }
    }

    // MARK: - Step 1: Saved Course + Partial Scope + Context

    private var courseAndContextStepView: some View {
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

            Section("Run Info") {
                TextField("Run Title (optional, e.g. Kip — Attempt 2)", text: $viewModel.runTitle)
            }

            Section {
                // Option: No course map
                Button {
                    viewModel.selectCourse(nil)
                } label: {
                    HStack {
                        Label("No Course Map (Auto-detect)", systemImage: "sparkles")
                            .foregroundStyle(.primary)
                        Spacer()
                        if viewModel.selectedCourse == nil {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                }

                // Saved reusable courses
                ForEach(savedCourses) { course in
                    Button {
                        viewModel.selectCourse(course)
                    } label: {
                        HStack(spacing: 10) {
                            if let data = course.loadMapJPEGData(), let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(course.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("\(course.obstacleCount) obstacles")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if viewModel.selectedCourse?.id == course.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }

                Button {
                    showAddCourseSheet = true
                } label: {
                    Label("Add New Course Map...", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("Course Map (Reusable)")
            } footer: {
                Text("Upload a course map once and reuse it across multiple dogs, handlers, or practice reps without re-uploading.")
            }

            // Camera angle + Partial course range when a course is selected
            if let selectedCourse = viewModel.selectedCourse {
                Section("Course Options") {
                    Picker("Camera Position on Map", selection: $viewModel.cameraViewpoint) {
                        ForEach(CameraViewpoint.allCases) { vp in
                            Text(vp.rawValue).tag(vp)
                        }
                    }

                    if !viewModel.availableObstacleNumbers.isEmpty {
                        Toggle("Partial Course / Sequence Only", isOn: $viewModel.isPartialCourse)

                        if viewModel.isPartialCourse {
                            Picker("Start Obstacle", selection: $viewModel.startObstacleNumber) {
                                ForEach(viewModel.availableObstacleNumbers, id: \.self) { num in
                                    Text("#\(num) \(obstacleName(for: num, in: selectedCourse))").tag(num)
                                }
                            }
                            .onChange(of: viewModel.startObstacleNumber) { _, newStart in
                                if viewModel.endObstacleNumber < newStart {
                                    viewModel.endObstacleNumber = newStart
                                }
                            }

                            Picker("End Obstacle", selection: $viewModel.endObstacleNumber) {
                                ForEach(viewModel.availableObstacleNumbers.filter { $0 >= viewModel.startObstacleNumber }, id: \.self) { num in
                                    Text("#\(num) \(obstacleName(for: num, in: selectedCourse))").tag(num)
                                }
                            }
                        }
                    }
                }
            }

            Section {
                TextField(
                    "e.g. Practicing obstacles 7–12 only, working on rear cross before weave entry...",
                    text: $viewModel.runContextNotes,
                    axis: .vertical
                )
                .lineLimit(2...4)
            } header: {
                Text("Run Context / Focus (Optional)")
            } footer: {
                Text("Tell Pawse if this is a partial sequence, a second attempt, or a specific handling move you want feedback on.")
            }

            Section {
                Button {
                    viewModel.errorMessage = nil
                    viewModel.step = .videoSelection
                } label: {
                    Text("Continue to Run Video")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
    }

    // MARK: - Step 2: Video Selection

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
                Text("Videos are compressed locally to 1080p H.264/MP4 with original audio, then uploaded in the background so you can switch apps or lock your iPhone.")
            }

            Section("Analysis Configuration") {
                LabeledContent("Course", value: viewModel.selectedCourse?.name ?? "None")
                LabeledContent("Scope", value: viewModel.scopeSummaryText)
                LabeledContent("Model", value: profile.selectedModel.rawValue)
                LabeledContent("Sampling Rate", value: "\(Int(profile.videoFPS)) FPS")
                LabeledContent("Ruleset", value: profile.ruleset.rawValue)
                if !viewModel.runContextNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Run Context")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.runContextNotes)
                            .font(.subheadline)
                    }
                }
            }

            if let error = viewModel.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            if analysisManager.isRunning {
                Section {
                    Label("Another run is currently analyzing in the background. Wait for it to finish before starting a new one.", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section {
                Button {
                    startAnalysis()
                } label: {
                    Label("Analyze Run with Gemini", systemImage: "sparkles")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    viewModel.sourceVideoURL == nil
                        || viewModel.isLoadingVideoItem
                        || !viewModel.hasAPIKey
                        || analysisManager.isRunning
                )
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Button("Back to Course & Context") {
                    viewModel.step = .courseAndContext
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
    }

    private func obstacleName(for number: Int, in course: SavedCourse) -> String {
        course.manifest.first(where: { $0.number == number })?.obstacleType ?? ""
    }

    private func startAnalysis() {
        guard let request = viewModel.buildJobRequest() else { return }
        viewModel.step = .analyzing
        analysisManager.startAnalysis(request: request, modelContext: modelContext) { createdRun in
            onRunCreated(createdRun)
        }
    }
}
