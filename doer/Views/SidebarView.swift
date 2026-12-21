import SwiftUI

struct SidebarView: View {
    @Environment(DoerStore.self) private var store

    var body: some View {
        List(selection: Binding(
            get: { store.selectedScope },
            set: { newScope in
                guard let newScope else { return }
                Task { await store.selectScope(newScope) }
            }
        )) {
            Section {
                scopeRow(title: "All", systemImage: "tray.full", count: store.stats.totalTodoLists)
                    .tag(ScopeItem.all)
                scopeRow(title: "Pinned", systemImage: "star.fill", count: store.stats.pinnedTodoLists, iconColor: .yellow)
                    .tag(ScopeItem.pinned)
                scopeRow(title: "Standalone", systemImage: "doc.text", count: store.stats.standaloneTodoLists)
                    .tag(ScopeItem.standalone)
            }

            Section {
                if store.projects.isEmpty {
                    Text("No projects")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.projects) { project in
                        scopeRow(
                            title: project.name,
                            systemImage: "folder",
                            count: project.todoListsCount
                        )
                        .tag(ScopeItem.project(id: project.id))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                store.pendingDelete = .project(project)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                store.presentedSheet = .editProject(project)
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                        .contextMenu {
                            Button {
                                store.presentedSheet = .newTodoList(defaultProjectID: project.id)
                            } label: {
                                Label("New List in Project", systemImage: "plus")
                            }
                            Button {
                                store.presentedSheet = .editProject(project)
                            } label: {
                                Label("Edit Project", systemImage: "pencil")
                            }
                            Divider()
                            Button(role: .destructive) {
                                store.pendingDelete = .project(project)
                            } label: {
                                Label("Delete Project", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                HStack {
                    Text("Projects")
                    Spacer()
                    Button {
                        store.presentedSheet = .newProject
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.weight(.semibold))
                    }
                    .accessibilityLabel("New project")
                }
            }

            Section("Pinned") {
                if store.pinnedTodoLists.isEmpty {
                    Text("No pinned lists")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.pinnedTodoLists) { list in
                        Label {
                            Text(list.title)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        }
                        .tag(ScopeItem.pinnedTodoList(id: list.id))
                        .contextMenu {
                            Button {
                                Task { await store.togglePin(todoListID: list.id) }
                            } label: {
                                Label("Unpin", systemImage: "star.slash")
                            }
                            Button {
                                store.presentedSheet = .editTodoList(list)
                            } label: {
                                Label("Edit List", systemImage: "pencil")
                            }
                        }
                    }
                }
            }

            Section("Server") {
                Button {
                    store.presentedSheet = .settings
                } label: {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(EndpointConfig.displayHost(for: store.baseURL))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(statusCaption)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .accessibilityLabel("Server endpoint settings")
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Doer")
        .refreshable {
            await store.reloadAll()
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    store.presentedSheet = .settings
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    store.presentedSheet = .newProject
                } label: {
                    Label("New Project", systemImage: "folder.badge.plus")
                }
                Button {
                    Task { await store.reloadAll() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isRefreshing)
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }

    private func scopeRow(title: String, systemImage: String, count: Int, iconColor: Color? = nil) -> some View {
        HStack {
            Label {
                Text(title)
                    .lineLimit(1)
            } icon: {
                if let iconColor {
                    Image(systemName: systemImage)
                        .foregroundStyle(iconColor)
                } else {
                    Image(systemName: systemImage)
                }
            }
            Spacer()
            Text("\(count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var statusColor: Color {
        switch store.connectionState {
        case .connected: return .green
        case .connecting: return .orange
        case .failed: return .red
        case .unknown: return .gray
        }
    }

    private var statusCaption: String {
        switch store.connectionState {
        case .connected:
            return "\(store.stats.totalTodoLists) lists · \(store.stats.totalProjects) projects · \(store.stats.totalAttachments) files"
        case .connecting:
            return "Connecting…"
        case .failed:
            return "Unreachable — tap to configure"
        case .unknown:
            return "Tap to configure endpoint"
        }
    }
}
