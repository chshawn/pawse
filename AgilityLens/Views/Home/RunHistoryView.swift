import SwiftData
import SwiftUI

struct RunHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveAnalysisManager.self) private var analysisManager
    @Query(sort: \AgilityRun.createdAt, order: .reverse) private var runs: [AgilityRun]

    @State private var viewModel = RunHistoryViewModel()
    @State private var navigationPath = NavigationPath()
    @State private var showNewRunSheet = false
    @State private var showActiveProgressSheet = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if runs.isEmpty && !analysisManager.isRunning && analysisManager.errorMessage == nil {
                    emptyStateView
                } else {
                    runsListView
                }
            }
            .navigationTitle("Pawse")
            .navigationDestination(for: AgilityRun.self) { run in
                RunReviewView(run: run)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewRunSheet = true
                    } label: {
                        Label("New Run", systemImage: "plus.circle.fill")
                    }
                    .disabled(analysisManager.isRunning)
                }
            }
            .sheet(isPresented: $showNewRunSheet) {
                NewRunFlowView { createdRun in
                    showNewRunSheet = false
                    navigationPath.append(createdRun)
                }
            }
            .sheet(isPresented: $showActiveProgressSheet) {
                NavigationStack {
                    AnalysisProgressView(
                        analysisManager: analysisManager,
                        onRetry: {
                            analysisManager.retryLast(modelContext: modelContext) { run in
                                showActiveProgressSheet = false
                                navigationPath.append(run)
                            }
                        },
                        onBack: {
                            analysisManager.clearError()
                            showActiveProgressSheet = false
                        },
                        onRunInBackground: {
                            showActiveProgressSheet = false
                        }
                    )
                    .navigationTitle("Active Analysis")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Hide") { showActiveProgressSheet = false }
                        }
                    }
                }
            }
            .alert("Error", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    private var emptyStateView: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "figure.run.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.tint)
                    .padding(.top, 40)

                VStack(spacing: 8) {
                    Text("Ready to Analyze a Run")
                        .font(.title2.bold())
                    Text("Save a course map once in Courses, then analyze full or partial runs with obstacle-by-obstacle traffic-light scoring and competition handling feedback.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                VStack(spacing: 12) {
                    Button {
                        showNewRunSheet = true
                    } label: {
                        Label("Analyze New Run", systemImage: "video.badge.plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        Task {
                            if let sampleRun = await viewModel.loadSampleRun(context: modelContext) {
                                navigationPath.append(sampleRun)
                            }
                        }
                    } label: {
                        if viewModel.isLoadingSample {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Generating Sample Run...")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        } else {
                            Label("Load Sample Run (Mock Mode)", systemImage: "sparkles.tv")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoadingSample)
                }
                .padding(.horizontal, 24)
            }
        }
    }

    private var runsListView: some View {
        List {
            if analysisManager.isRunning || analysisManager.errorMessage != nil {
                Section("Background Analysis") {
                    Button {
                        showActiveProgressSheet = true
                    } label: {
                        activeAnalysisBanner
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                Button {
                    Task {
                        if let sampleRun = await viewModel.loadSampleRun(context: modelContext) {
                            navigationPath.append(sampleRun)
                        }
                    }
                } label: {
                    HStack {
                        Label("Load Sample Run (Mock Mode)", systemImage: "sparkles.tv")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if viewModel.isLoadingSample {
                            ProgressView()
                        } else {
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .disabled(viewModel.isLoadingSample)
            }

            if !runs.isEmpty {
                Section("Run History") {
                    ForEach(runs) { run in
                        NavigationLink(value: run) {
                            RunRowView(run: run)
                        }
                    }
                    .onDelete { indexSet in
                        let toDelete = indexSet.map { runs[$0] }
                        viewModel.deleteRuns(toDelete, context: modelContext)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var activeAnalysisBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if analysisManager.errorMessage != nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(analysisManager.activeJobTitle.isEmpty ? "Analyzing Run..." : analysisManager.activeJobTitle)
                        .font(.subheadline.weight(.semibold))
                    Text(analysisManager.errorMessage ?? analysisManager.statusMessage)
                        .font(.caption)
                        .foregroundStyle(analysisManager.errorMessage != nil ? .red : .secondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            if analysisManager.isRunning {
                if analysisManager.pipelineStage == .compressing {
                    ProgressView(value: analysisManager.compressionProgress)
                        .progressViewStyle(.linear)
                } else if analysisManager.pipelineStage == .uploading {
                    ProgressView(value: analysisManager.uploadProgress)
                        .progressViewStyle(.linear)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
