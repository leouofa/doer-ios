import SwiftUI

struct TodoListFormSheet: View {
    @Environment(DoerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let existingList: TodoList?
    let defaultProjectID: Int64?

    @State private var title: String = ""
    @State private var selectedProjectID: Int64?
    @State private var isPinned: Bool = false
    @State private var isSaving = false
    @FocusState private var titleFocused: Bool

    init(todoList: TodoList? = nil, defaultProjectID: Int64? = nil) {
        self.existingList = todoList
        self.defaultProjectID = defaultProjectID
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Todo List") {
                    TextField("Title", text: $title)
                        .focused($titleFocused)

                    Picker("Project", selection: $selectedProjectID) {
                        Text("Standalone (No Project)").tag(Int64?.none)
                        ForEach(store.projects) { project in
                            Text(project.name).tag(Int64?.some(project.id))
                        }
                    }

                    Toggle(isOn: $isPinned) {
                        Label("Pinned", systemImage: "star")
                    }
                }
            }
            .navigationTitle(existingList == nil ? "New Todo List" : "Edit Todo List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text(existingList == nil ? "Create" : "Save")
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if let existingList {
                    title = existingList.title
                    selectedProjectID = existingList.projectID
                    isPinned = existingList.pinned
                } else {
                    selectedProjectID = defaultProjectID
                }
                titleFocused = true
            }
        }
        .presentationDetents([.medium])
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }

        let success: Bool
        if let existingList {
            success = await store.updateTodoListMetadata(
                id: existingList.id,
                title: title,
                projectID: selectedProjectID,
                pinned: isPinned
            )
        } else {
            success = await store.createTodoList(
                title: title,
                projectID: selectedProjectID,
                pinned: isPinned
            )
        }
        if success {
            dismiss()
        }
    }
}
