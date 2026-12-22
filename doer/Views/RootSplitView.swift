import SwiftUI

struct RootSplitView: View {
    @Environment(DoerStore.self) private var store

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var preferredCompactColumn: NavigationSplitViewColumn = .content

    var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            NavigationSplitView(
                columnVisibility: $columnVisibility,
                preferredCompactColumn: $preferredCompactColumn
            ) {
                SidebarView(preferredCompactColumn: $preferredCompactColumn)
                    .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
            } content: {
                TodoListsView()
                    .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 420)
            } detail: {
                TodoListDetailView()
            }
            .navigationSplitViewStyle(.balanced)
            .allowsHitTesting(store.editingMarkdownDetail == nil)
            .accessibilityHidden(store.editingMarkdownDetail != nil)

            if let detail = store.editingMarkdownDetail {
                MarkdownEditorSheet(detail: detail) {
                    store.editingMarkdownDetail = nil
                }
                .id(detail.id)
                .background(Color(.systemBackground).ignoresSafeArea())
                .transition(.move(edge: .trailing))
                .zIndex(1)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.88), value: store.editingMarkdownDetail?.id)
        .sheet(item: $bindableStore.presentedSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsSheet()
            case .newProject:
                ProjectFormSheet()
            case .editProject(let project):
                ProjectFormSheet(project: project)
            case .newTodoList(let defaultProjectID):
                TodoListFormSheet(defaultProjectID: defaultProjectID)
            case .editTodoList(let list):
                TodoListFormSheet(todoList: list)
            case .quickAddTask(let detail):
                QuickAddTaskSheet(detail: detail)
            case .attachments(let todoListID, let title):
                AttachmentsSheet(todoListID: todoListID, todoListTitle: title)
            }
        }
        .alert(
            store.pendingDelete?.title ?? "Confirm Delete",
            isPresented: Binding(
                get: { store.pendingDelete != nil },
                set: { isPresented in
                    if !isPresented { store.pendingDelete = nil }
                }
            ),
            presenting: store.pendingDelete
        ) { target in
            Button("Delete", role: .destructive) {
                Task { await store.confirmDelete(target) }
            }
            Button("Cancel", role: .cancel) {
                store.pendingDelete = nil
            }
        } message: { target in
            Text(target.message)
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastBanner(message: toast) {
                    store.dismissToast()
                }
                .padding(.bottom, 16)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: store.toast)
        .task {
            await store.bootstrapIfNeeded()
        }
    }
}
