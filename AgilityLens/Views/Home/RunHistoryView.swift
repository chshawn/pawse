import SwiftData
import SwiftUI

struct RunHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AgilityRun.createdAt, order: .reverse) private var runs: [AgilityRun]

    @State private var viewModel = RunHistoryViewModel()
    @State private var navigationPath = NavigationPath()
    @State private var showNewRunSheet = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if runs.isEmpty {
                    emptyStateView
                } else {
                    runsListView
                }
            }
            .navigationTitle("AgilityLens")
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
                }
            }
            .sheet(isPresented: $showNewRunSheet) {
                NewRunFlowView { createdRun in
                    showNewRunSheet = false
                    navigationPath.append(createdRun)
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
                    Text("Upload an agility run video (and optional course map) for obstacle-by-obstacle traffic-light scoring and competition handling feedback.")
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
        .listStyle(.insetGrouped)
    }
}
