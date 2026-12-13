import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct AddCourseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var onCourseSaved: ((SavedCourse) -> Void)? = nil

    @State private var courseName: String = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var mapJPEGData: Data?
    @State private var mapPreviewImage: UIImage?
    @State private var cameraViewpoint: CameraViewpoint = .auto
    @State private var extractedManifest: [CourseManifestItem] = []
    @State private var isExtracting: Bool = false
    @State private var showManifestReview: Bool = false
    @State private var errorMessage: String?

    private let geminiClient = GeminiClient()

    private var hasAPIKey: Bool {
        KeychainService.loadGeminiAPIKey() != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if !hasAPIKey {
                    Section {
                        Label(
                            "Add your Gemini API key in Settings to extract obstacle numbers automatically.",
                            systemImage: "key.slash.fill"
                        )
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                    }
                }

                Section("Course Details") {
                    TextField("Course Name (e.g. Sunday JWW Ring 1)", text: $courseName)
                }

                Section {
                    PhotosPicker(
                        selection: $selectedPhotoItem,
                        matching: .images
                    ) {
                        Label(
                            mapPreviewImage == nil ? "Select Course Map Photo" : "Replace Course Map Photo",
                            systemImage: "map.fill"
                        )
                    }
                    .onChange(of: selectedPhotoItem) { _, _ in
                        Task { await loadAndExtractMap() }
                    }

                    if let preview = mapPreviewImage {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .frame(maxWidth: .infinity)

                        Picker("Default Camera Position", selection: $cameraViewpoint) {
                            ForEach(CameraViewpoint.allCases) { vp in
                                Text(vp.rawValue).tag(vp)
                            }
                        }
                    }

                    if isExtracting {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Extracting obstacles with Gemini...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !extractedManifest.isEmpty {
                        Button {
                            showManifestReview = true
                        } label: {
                            HStack {
                                Label("Edit Obstacle Sequence (\(extractedManifest.count))", systemImage: "checklist")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                } header: {
                    Text("Course Map Image")
                } footer: {
                    Text("Saved courses can be reused across multiple dogs, handlers, and full or partial practice runs without re-uploading the map.")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveCourse()
                    }
                    .fontWeight(.semibold)
                    .disabled(mapJPEGData == nil || isExtracting)
                }
            }
            .sheet(isPresented: $showManifestReview) {
                ManifestReviewSheet(items: $extractedManifest)
            }
        }
    }

    private func loadAndExtractMap() async {
        guard let item = selectedPhotoItem else { return }
        errorMessage = nil
        do {
            guard let rawData = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: rawData),
                  let jpeg = uiImage.jpegData(compressionQuality: 0.9) else {
                errorMessage = "Could not load the selected image."
                return
            }
            mapPreviewImage = uiImage
            mapJPEGData = jpeg

            guard let apiKey = KeychainService.loadGeminiAPIKey() else { return }
            isExtracting = true
            defer { isExtracting = false }

            let profile = HandlerProfile.load()
            let items = try await geminiClient.extractCourseMap(
                jpegData: jpeg,
                model: profile.selectedModel,
                apiKey: apiKey
            )
            extractedManifest = items
            showManifestReview = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveCourse() {
        guard let mapJPEGData else { return }
        do {
            let relativePath = try MediaStorageService.saveMapImageData(mapJPEGData)
            let trimmedName = courseName.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = trimmedName.isEmpty
                ? "Course \(Date().formatted(date: .abbreviated, time: .shortened))"
                : trimmedName

            let course = SavedCourse(
                name: finalName,
                createdAt: Date(),
                mapImageRelativePath: relativePath,
                manifest: extractedManifest,
                defaultCameraViewpoint: cameraViewpoint
            )
            modelContext.insert(course)
            try modelContext.save()
            onCourseSaved?(course)
            dismiss()
        } catch {
            errorMessage = "Could not save course: \(error.localizedDescription)"
        }
    }
}
