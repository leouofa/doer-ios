import SwiftUI

struct TodoListsView: View {
    @Environment(DoerStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let searchBinding = Binding(
            get: { store.searchQuery },
            set: { store.scheduleSearch($0) }
        )

        Group {
            if case .failed(let message) = store.connectionState, store.todoLists.isEmpty {
                ContentUnavailableView {
                    Label("Cannot Connect", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("\(message)\n\nEndpoint: \(store.baseURL)")
                } actions: {
                    Button("Open Settings") {
                        store.presentedSheet = .settings
                    }
                    .buttonStyle(.glassProminent)

                    Button("Retry") {
                        Task { await store.reloadAll() }
                    }
                    .buttonStyle(.glass)
                }
            } else if store.isLoadingLists && store.todoLists.isEmpty {
                ProgressView("Loading lists…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.todoLists.isEmpty {
                ContentUnavailableView {
                    Label("No Todo Lists", systemImage: "checklist")
                } description: {
                    if !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("No lists match “\(store.searchQuery)”.")
                    } else {
                        Text("Create a new todo list to get started.")
                    }
                } actions: {
                    if !store.searchQuery.isEmpty {
                        Button("Clear Search") {
                            store.scheduleSearch("")
                        }
                        .buttonStyle(.glass)
                    } else {
                        Button("New Todo List") {
                            store.presentedSheet = .newTodoList(defaultProjectID: store.selectedScope?.projectID)
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
            } else {
                List(selection: Binding(
                    get: { store.selectedTodoListID },
                    set: { store.selectTodoList(id: $0) }
                )) {
                    ForEach(store.todoLists) { list in
                        TodoListRow(list: list)
                            .tag(list.id)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    Task { await store.togglePin(todoListID: list.id) }
                                } label: {
                                    Label(list.pinned ? "Unpin" : "Pin", systemImage: list.pinned ? "star.slash" : "star.fill")
                                }
                                .tint(.yellow)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    store.pendingDelete = .todoList(list)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }

                                Button {
                                    store.presentedSheet = .editTodoList(list)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                            .contextMenu {
                                Button {
                                    Task { await store.togglePin(todoListID: list.id) }
                                } label: {
                                    Label(list.pinned ? "Unpin" : "Pin", systemImage: list.pinned ? "star.slash" : "star")
                                }

                                Button {
                                    store.presentedSheet = .editTodoList(list)
                                } label: {
                                    Label("Edit List", systemImage: "pencil")
                                }

                                Button {
                                    store.presentedSheet = .attachments(todoListID: list.id, title: list.title)
                                } label: {
                                    Label("Attachments (\(list.attachmentsCount))", systemImage: "paperclip")
                                }

                                Divider()

                                Button(role: .destructive) {
                                    store.pendingDelete = .todoList(list)
                                } label: {
                                    Label("Delete List", systemImage: "trash")
                                }
                            }
                    }
                    .onMove(perform: store.canReorderCurrentList ? { source, destination in
                        Task { await store.movePinnedTodoLists(from: source, to: destination) }
                    } : nil)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(store.currentScopeTitle)
        .searchable(text: searchBinding, prompt: "Search todo lists")
        .refreshable {
            await store.reloadAll()
        }
        .toolbar {
            if horizontalSizeClass == .compact {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.presentedSheet = .settings
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            if store.canReorderCurrentList && store.todoLists.count > 1 {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.presentedSheet = .newTodoList(defaultProjectID: store.selectedScope?.projectID)
                } label: {
                    Label("New List", systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

private struct TodoListRow: View {
    let list: TodoList

    var body: some View {
        let progress = ChecklistParser.progress(list.body ?? "")

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if list.pinned {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }
                Text(list.title)
                    .font(.headline)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                if progress.total > 0 {
                    Text("\(progress.completed)/\(progress.total)")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(progressTint(done: progress.completed, total: progress.total).opacity(0.16), in: .capsule)
                        .foregroundStyle(progressTint(done: progress.completed, total: progress.total))
                }

                if list.attachmentsCount > 0 {
                    Label("\(list.attachmentsCount)", systemImage: "paperclip")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.blue)
                }

                if let projectName = list.projectName {
                    Text(projectName)
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.14), in: .capsule)
                        .foregroundStyle(.purple)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                let updated = Formatting.dateShort(list.updatedAt)
                if !updated.isEmpty {
                    Text(updated)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 3)
    }

    private func progressTint(done: Int, total: Int) -> Color {
        if done == total { return .green }
        if done > 0 { return .orange }
        return .secondary
    }
}
