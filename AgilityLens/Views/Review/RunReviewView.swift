import SwiftUI
import UIKit

struct RunReviewView: View {
    @State private var viewModel: RunReviewViewModel
    @State private var showCourseMapSheet = false

    init(run: AgilityRun) {
        _viewModel = State(initialValue: RunReviewViewModel(run: run))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top Half: Sticky Video Player
            AgilityVideoPlayerView(viewModel: viewModel)

            Divider()

            // Segmented Tabs
            Picker("Review Section", selection: $viewModel.selectedTab) {
                ForEach(ReviewTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.systemBackground))

            Divider()

            // Bottom Half: Obstacles or Coach
            Group {
                switch viewModel.selectedTab {
                case .obstacles:
                    ObstaclesListView(viewModel: viewModel)
                case .coach:
                    CoachFeedbackView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle(viewModel.run.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if viewModel.run.mapImageURL != nil {
                    Button {
                        showCourseMapSheet = true
                    } label: {
                        Image(systemName: "map")
                    }
                    .accessibilityLabel("View Course Map")
                }
            }
        }
        .sheet(isPresented: $showCourseMapSheet) {
            CourseMapPreviewSheet(run: viewModel.run)
        }
        .onDisappear {
            viewModel.cleanup()
        }
    }
}

private struct CourseMapPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let run: AgilityRun

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let url = run.mapImageURL,
                       let data = try? Data(contentsOf: url),
                       let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding(.horizontal)
                    }

                    let manifest = run.decodedCourseManifest
                    if !manifest.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Verified Course Manifest")
                                .font(.headline)
                            ForEach(manifest) { item in
                                HStack {
                                    Text("#\(item.number)")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .frame(width: 32, alignment: .leading)
                                    Text(item.obstacleType)
                                        .font(.subheadline)
                                    Spacer()
                                    if !item.notes.isEmpty {
                                        Text(item.notes)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Divider()
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Course Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
