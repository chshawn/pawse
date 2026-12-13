import SwiftData
import SwiftUI
import UIKit

struct CoursesLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedCourse.createdAt, order: .reverse) private var courses: [SavedCourse]

    @State private var showAddCourseSheet = false
    @State private var editingCourse: SavedCourse?

    var body: some View {
        NavigationStack {
            Group {
                if courses.isEmpty {
                    ContentUnavailableView {
                        Label("No Saved Courses", systemImage: "map")
                    } description: {
                        Text("Upload a course map once and reuse it across multiple runs, dogs, or partial obstacle sequences.")
                    } actions: {
                        Button {
                            showAddCourseSheet = true
                        } label: {
                            Label("Add Course Map", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(courses) { course in
                            Button {
                                editingCourse = course
                            } label: {
                                CourseRowView(course: course)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete(perform: deleteCourses)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Courses")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddCourseSheet = true
                    } label: {
                        Label("Add Course", systemImage: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddCourseSheet) {
                AddCourseSheet()
            }
            .sheet(item: $editingCourse) { course in
                SavedCourseDetailSheet(course: course)
            }
        }
    }

    private func deleteCourses(at offsets: IndexSet) {
        for index in offsets {
            let course = courses[index]
            MediaStorageService.deleteFile(relativePath: course.mapImageRelativePath)
            modelContext.delete(course)
        }
        try? modelContext.save()
    }
}

private struct CourseRowView: View {
    let course: SavedCourse

    var body: some View {
        HStack(spacing: 12) {
            if let data = course.loadMapJPEGData(), let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.secondarySystemFill))
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: "map")
                            .foregroundStyle(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(course.name)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text("\(course.obstacleCount) obstacles")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    if course.defaultCameraViewpoint != .auto {
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text(course.defaultCameraViewpoint.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Text(course.createdAt, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

private struct SavedCourseDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var course: SavedCourse
    @State private var manifestItems: [CourseManifestItem] = []
    @State private var showManifestEditor = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Course Info") {
                    TextField("Course Name", text: $course.name)
                    Picker(
                        "Default Camera Position",
                        selection: Binding(
                            get: { course.defaultCameraViewpoint },
                            set: {
                                course.defaultCameraViewpoint = $0
                                try? modelContext.save()
                            }
                        )
                    ) {
                        ForEach(CameraViewpoint.allCases) { vp in
                            Text(vp.rawValue).tag(vp)
                        }
                    }
                }

                if let data = course.loadMapJPEGData(), let uiImage = UIImage(data: data) {
                    Section("Course Map") {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .frame(maxWidth: .infinity)
                    }
                }

                Section("Obstacles (\(manifestItems.count))") {
                    Button {
                        showManifestEditor = true
                    } label: {
                        Label("Edit / Reorder Obstacles", systemImage: "pencil")
                    }

                    ForEach(manifestItems) { item in
                        HStack(alignment: .top) {
                            Text("#\(item.number)")
                                .font(.subheadline.bold().monospacedDigit())
                                .frame(width: 32, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.obstacleType)
                                    .font(.subheadline)
                                if !item.notes.isEmpty {
                                    Text(item.notes)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Edit Course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        course.manifest = manifestItems
                        try? modelContext.save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                manifestItems = course.manifest
            }
            .sheet(isPresented: $showManifestEditor) {
                ManifestReviewSheet(items: $manifestItems)
            }
        }
    }
}
