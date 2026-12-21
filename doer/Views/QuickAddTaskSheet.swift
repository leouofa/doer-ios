import SwiftUI

struct QuickAddTaskSheet: View {
    @Environment(DoerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let detail: TodoListDetail

    @State private var taskText: String = ""
    @State private var sectionHeader: String = ""
    @State private var isSaving = false
    @FocusState private var taskFocused: Bool

    private var existingHeadings: [String] {
        ChecklistParser.extractHeadings(detail.body ?? "")
    }

    private var canSave: Bool {
        !taskText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("New Task") {
                    TextField("Task description (e.g. Review PR #42)", text: $taskText, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($taskFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            if canSave {
                                Task { await addTask() }
                            }
                        }
                }

                Section {
                    TextField("Section heading (optional)", text: $sectionHeader)
                        .textInputAutocapitalization(.sentences)

                    if !existingHeadings.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(existingHeadings, id: \.self) { heading in
                                    Button(heading) {
                                        sectionHeader = heading
                                    }
                                    .font(.caption.weight(.medium))
                                    .buttonStyle(.bordered)
                                    .tint(sectionHeader.caseInsensitiveCompare(heading) == .orderedSame ? .accentColor : .secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    Text("Section")
                } footer: {
                    Text("Appends `- [ ] <task>` under the matching heading, or creates a new `## <Section>` heading at the bottom of the list.")
                }
            }
            .navigationTitle("Quick Add Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await addTask() }
                    } label: {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Add")
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                taskFocused = true
            }
        }
        .presentationDetents([.medium])
    }

    private func addTask() async {
        isSaving = true
        defer { isSaving = false }
        let section = sectionHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        let success = await store.appendTask(
            taskText,
            sectionHeader: section.isEmpty ? nil : section,
            to: detail
        )
        if success {
            dismiss()
        }
    }
}
