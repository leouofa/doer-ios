import Foundation
import Observation
import SwiftUI
import UIKit

enum ConnectionState: Equatable {
    case unknown
    case connecting
    case connected
    case failed(String)

    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isError: Bool
}

enum DeleteTarget: Identifiable {
    case project(Project)
    case todoList(TodoList)
    case attachment(todoListID: Int64, attachment: Attachment)

    var id: String {
        switch self {
        case .project(let project): return "project:\(project.id)"
        case .todoList(let list): return "todoList:\(list.id)"
        case .attachment(let listID, let attachment): return "attachment:\(listID):\(attachment.id)"
        }
    }

    var title: String {
        switch self {
        case .project(let project): return "Delete Project “\(project.name)”?"
        case .todoList(let list): return "Delete List “\(list.title)”?"
        case .attachment(_, let attachment): return "Delete “\(attachment.filename)”?"
        }
    }

    var message: String {
        switch self {
        case .project:
            return "This permanently removes the project. Its todo lists may become standalone or be deleted depending on server settings."
        case .todoList:
            return "This permanently deletes the todo list and all its attachments."
        case .attachment:
            return "This permanently deletes the attached file from the server."
        }
    }
}

enum ActiveSheet: Identifiable {
    case settings
    case newProject
    case editProject(Project)
    case newTodoList(defaultProjectID: Int64?)
    case editTodoList(TodoList)
    case quickAddTask(TodoListDetail)
    case editMarkdown(TodoListDetail)
    case attachments(todoListID: Int64, title: String)

    var id: String {
        switch self {
        case .settings: return "settings"
        case .newProject: return "newProject"
        case .editProject(let p): return "editProject:\(p.id)"
        case .newTodoList(let pid): return "newTodoList:\(pid ?? -1)"
        case .editTodoList(let list): return "editTodoList:\(list.id)"
        case .quickAddTask(let detail): return "quickAdd:\(detail.id)"
        case .editMarkdown(let detail): return "editMarkdown:\(detail.id)"
        case .attachments(let id, _): return "attachments:\(id)"
        }
    }
}

@MainActor
@Observable
final class DoerStore {
    // Endpoint Configuration (unauthenticated only)
    var baseURL: String
    var savedHosts: [String]
    var connectionState: ConnectionState = .unknown

    // Server Data
    var stats = Stats()
    var projects: [Project] = []
    var pinnedTodoLists: [TodoList] = []
    var todoLists: [TodoList] = []
    var currentDetail: TodoListDetail?
    var checklistItems: [ChecklistItem] = []
    var markdownBlocks: [MarkdownBlock] = []

    // Selection & Search
    var selectedScope: ScopeItem? = .all
    var selectedTodoListID: Int64?
    var searchQuery: String = ""

    // UI State
    var isRefreshing = false
    var isLoadingLists = false
    var isLoadingDetail = false
    var isMutating = false
    var toast: ToastMessage?
    var presentedSheet: ActiveSheet?
    var pendingDelete: DeleteTarget?

    private let client: DoerAPIClient
    private var searchTask: Task<Void, Never>?
    private var detailTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var hasBootstrapped = false

    init() {
        let initialURL = EndpointConfig.loadBaseURL()
        self.baseURL = initialURL
        self.savedHosts = EndpointConfig.loadSavedHosts()
        self.client = DoerAPIClient(baseURL: initialURL)
    }

    var currentScopeTitle: String {
        switch selectedScope ?? .all {
        case .all:
            return "All"
        case .pinned:
            return "Pinned"
        case .standalone:
            return "Standalone"
        case .project(let id):
            return projects.first(where: { $0.id == id })?.name ?? "Project"
        case .pinnedTodoList(let id):
            return pinnedTodoLists.first(where: { $0.id == id })?.title ?? "Pinned List"
        }
    }

    var selectedTodoListSummary: TodoList? {
        guard let selectedTodoListID else { return nil }
        return todoLists.first(where: { $0.id == selectedTodoListID })
            ?? pinnedTodoLists.first(where: { $0.id == selectedTodoListID })
            ?? currentDetail?.asTodoList
    }

    var canReorderCurrentList: Bool {
        selectedScope == .pinned && searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func resolvedAttachmentURL(_ rawURL: String) -> URL? {
        EndpointConfig.resolveURL(rawURL, baseURL: baseURL)
    }

    // MARK: - Lifecycle

    func bootstrapIfNeeded() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        await reloadAll()
    }

    // MARK: - Endpoint Settings

    func applyEndpoint(_ rawURL: String) async {
        let normalized = EndpointConfig.normalizeURL(rawURL)
        guard EndpointConfig.isValidEndpoint(normalized) else {
            showToast("Please enter a valid http:// or https:// URL.", isError: true)
            return
        }

        baseURL = normalized
        EndpointConfig.saveBaseURL(normalized)
        savedHosts = EndpointConfig.addSavedHost(normalized)
        await client.setBaseURL(normalized)

        // Reset stale view data when switching servers
        stats = Stats()
        projects = []
        pinnedTodoLists = []
        todoLists = []
        selectedScope = .all
        selectedTodoListID = nil
        clearDetail()

        showToast("Switched endpoint to \(EndpointConfig.displayHost(for: normalized))", isError: false)
        await reloadAll()
    }

    func addHost(_ rawURL: String) {
        let normalized = EndpointConfig.normalizeURL(rawURL)
        guard EndpointConfig.isValidEndpoint(normalized) else {
            showToast("Invalid host URL.", isError: true)
            return
        }
        savedHosts = EndpointConfig.addSavedHost(normalized)
    }

    func removeHost(_ rawURL: String) {
        savedHosts = EndpointConfig.removeSavedHost(rawURL)
    }

    func testConnection(to rawURL: String) async -> Result<Stats, Error> {
        let normalized = EndpointConfig.normalizeURL(rawURL)
        guard EndpointConfig.isValidEndpoint(normalized) else {
            return .failure(DoerAPIError.invalidEndpoint(rawURL))
        }
        do {
            let serverStats = try await client.getStats(against: normalized)
            return .success(serverStats)
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Data Loading

    func reloadAll() async {
        isRefreshing = true
        connectionState = .connecting
        defer { isRefreshing = false }

        do {
            async let statsRequest = client.getStats()
            async let projectsRequest = client.listProjects()
            async let pinnedRequest = client.listTodoLists(pinned: true)

            let (fetchedStats, fetchedProjects, fetchedPinned) = try await (
                statsRequest,
                projectsRequest,
                pinnedRequest
            )

            stats = fetchedStats
            projects = fetchedProjects
            pinnedTodoLists = TodoListSorting.sortedPinned(fetchedPinned)
            connectionState = .connected

            if let scope = selectedScope {
                switch scope {
                case .project(let id) where !projects.contains(where: { $0.id == id }):
                    selectedScope = .all
                case .pinnedTodoList(let id) where !pinnedTodoLists.contains(where: { $0.id == id }):
                    selectedScope = .all
                default:
                    break
                }
            } else {
                selectedScope = .all
            }

            await loadTodoLists(preserveSelection: true)
        } catch {
            connectionState = .failed(error.localizedDescription)
            showToast("Connection error: \(error.localizedDescription)", isError: true)
        }
    }

    func refreshSidebarMetadata() async {
        do {
            async let statsRequest = client.getStats()
            async let projectsRequest = client.listProjects()
            async let pinnedRequest = client.listTodoLists(pinned: true)

            let (fetchedStats, fetchedProjects, fetchedPinned) = try await (
                statsRequest,
                projectsRequest,
                pinnedRequest
            )
            stats = fetchedStats
            projects = fetchedProjects
            pinnedTodoLists = TodoListSorting.sortedPinned(fetchedPinned)
            connectionState = .connected
        } catch {
            connectionState = .failed(error.localizedDescription)
        }
    }

    func selectScope(_ scope: ScopeItem) async {
        selectedScope = scope
        if case .pinnedTodoList(let id) = scope {
            selectedTodoListID = id
            await loadTodoLists(preserveSelection: true)
        } else {
            await loadTodoLists(preserveSelection: true)
        }
    }

    func scheduleSearch(_ newQuery: String) {
        searchQuery = newQuery
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await self?.loadTodoLists(preserveSelection: true)
        }
    }

    func loadTodoLists(preserveSelection: Bool) async {
        let scope = selectedScope ?? .all
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let queryParam = trimmedQuery.isEmpty ? nil : trimmedQuery

        isLoadingLists = true
        defer { isLoadingLists = false }

        do {
            let fetched: [TodoList]
            switch scope {
            case .all:
                fetched = TodoListSorting.sortedStandard(try await client.listTodoLists(query: queryParam))
            case .pinned:
                fetched = TodoListSorting.sortedPinned(try await client.listTodoLists(pinned: true, query: queryParam))
            case .standalone:
                fetched = TodoListSorting.sortedStandard(try await client.listTodoLists(scope: "standalone", query: queryParam))
            case .project(let projectID):
                fetched = TodoListSorting.sortedStandard(try await client.listTodoLists(projectID: projectID, query: queryParam))
            case .pinnedTodoList(let listID):
                if let match = pinnedTodoLists.first(where: { $0.id == listID }) {
                    if let queryParam, !match.title.localizedCaseInsensitiveContains(queryParam) {
                        fetched = []
                    } else {
                        fetched = [match]
                    }
                } else {
                    fetched = []
                }
            }

            todoLists = fetched
            connectionState = .connected

            if preserveSelection, let currentID = selectedTodoListID,
               fetched.contains(where: { $0.id == currentID }) {
                await loadDetail(id: currentID)
            } else if case .pinnedTodoList(let listID) = scope,
                      fetched.contains(where: { $0.id == listID }) {
                selectedTodoListID = listID
                await loadDetail(id: listID)
            } else if let first = fetched.first, UIDevice.current.userInterfaceIdiom == .pad {
                selectedTodoListID = first.id
                await loadDetail(id: first.id)
            } else if !fetched.contains(where: { $0.id == selectedTodoListID }) {
                selectedTodoListID = nil
                clearDetail()
            }
        } catch {
            connectionState = .failed(error.localizedDescription)
            showToast("Failed to load lists: \(error.localizedDescription)", isError: true)
        }
    }

    func selectTodoList(id: Int64?) {
        selectedTodoListID = id
        detailTask?.cancel()
        guard let id else {
            clearDetail()
            return
        }
        detailTask = Task { [weak self] in
            await self?.loadDetail(id: id)
        }
    }

    func loadDetail(id: Int64) async {
        isLoadingDetail = true
        defer { isLoadingDetail = false }

        do {
            let detail = try await client.getTodoList(id: id)
            guard selectedTodoListID == id else { return }
            applyDetail(detail)
            connectionState = .connected
        } catch {
            guard selectedTodoListID == id else { return }
            showToast("Failed to load list detail: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Checklist & Body Mutations

    func toggleChecklistItem(at index: Int) async {
        guard let detail = currentDetail else { return }
        let previousDetail = detail
        let originalBody = detail.body ?? ""
        guard let result = ChecklistParser.toggleItem(in: originalBody, at: index) else { return }

        // Optimistic update for snappy tactile response
        var optimistic = detail
        optimistic.body = result.markdown
        applyDetail(optimistic)
        updateSummary(with: optimistic.asTodoList)

        do {
            let input = TodoListInput(title: detail.title, body: result.markdown)
            let updated = try await client.updateTodoList(id: detail.id, input: input)
            if selectedTodoListID == detail.id {
                applyDetail(updated)
            }
            updateSummary(with: updated.asTodoList)
        } catch {
            if selectedTodoListID == detail.id {
                applyDetail(previousDetail)
            }
            updateSummary(with: previousDetail.asTodoList)
            showToast("Failed to update task: \(error.localizedDescription)", isError: true)
        }
    }

    func appendTask(_ taskText: String, sectionHeader: String?, to detail: TodoListDetail) async -> Bool {
        let updatedBody = ChecklistParser.appendToChecklist(
            currentMarkdown: detail.body ?? "",
            items: [taskText],
            sectionHeader: sectionHeader
        )
        guard updatedBody != (detail.body ?? "") else { return false }

        isMutating = true
        defer { isMutating = false }

        do {
            let input = TodoListInput(title: detail.title, body: updatedBody)
            let updated = try await client.updateTodoList(id: detail.id, input: input)
            if selectedTodoListID == detail.id {
                applyDetail(updated)
            }
            updateSummary(with: updated.asTodoList)
            showToast("Added task", isError: false)
            return true
        } catch {
            showToast("Failed to add task: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    func updateMarkdownBody(_ newBody: String, for detail: TodoListDetail) async -> Bool {
        isMutating = true
        defer { isMutating = false }

        do {
            let input = TodoListInput(title: detail.title, body: newBody)
            let updated = try await client.updateTodoList(id: detail.id, input: input)
            if selectedTodoListID == detail.id {
                applyDetail(updated)
            }
            updateSummary(with: updated.asTodoList)
            showToast("Saved Markdown", isError: false)
            return true
        } catch {
            showToast("Failed to save Markdown: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    // MARK: - Project CRUD

    func createProject(name: String, description: String?) async -> Bool {
        isMutating = true
        defer { isMutating = false }

        do {
            let trimmedDesc = description?.trimmingCharacters(in: .whitespacesAndNewlines)
            let input = ProjectInput(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                description: trimmedDesc?.isEmpty == true ? nil : trimmedDesc
            )
            let created = try await client.createProject(input)
            await refreshSidebarMetadata()
            selectedScope = .project(id: created.id)
            await loadTodoLists(preserveSelection: false)
            showToast("Created project “\(created.name)”", isError: false)
            return true
        } catch {
            showToast("Failed to create project: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    func updateProject(id: Int64, name: String, description: String?) async -> Bool {
        isMutating = true
        defer { isMutating = false }

        do {
            let trimmedDesc = description?.trimmingCharacters(in: .whitespacesAndNewlines)
            let input = ProjectInput(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                description: trimmedDesc ?? ""
            )
            let updated = try await client.updateProject(id: id, input: input)
            await refreshSidebarMetadata()
            if selectedScope == .project(id: id) {
                await loadTodoLists(preserveSelection: true)
            }
            showToast("Updated project “\(updated.name)”", isError: false)
            return true
        } catch {
            showToast("Failed to update project: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    // MARK: - Todo List CRUD & Pinning

    func createTodoList(title: String, projectID: Int64?, pinned: Bool) async -> Bool {
        isMutating = true
        defer { isMutating = false }

        do {
            let projectField: NullableField<Int64> = projectID.map(NullableField.value) ?? .null
            let input = TodoListInput(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                body: "",
                projectID: projectField,
                pinned: pinned
            )
            let created = try await client.createTodoList(input)
            await refreshSidebarMetadata()
            await loadTodoLists(preserveSelection: false)
            selectedTodoListID = created.id
            applyDetail(created)
            showToast("Created “\(created.title)”", isError: false)
            return true
        } catch {
            showToast("Failed to create list: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    func updateTodoListMetadata(id: Int64, title: String, projectID: Int64?, pinned: Bool) async -> Bool {
        isMutating = true
        defer { isMutating = false }

        do {
            // Explicitly encode `null` when moving back to Standalone!
            let projectField: NullableField<Int64> = projectID.map(NullableField.value) ?? .null
            let input = TodoListInput(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                body: nil,
                projectID: projectField,
                pinned: pinned
            )
            let updated = try await client.updateTodoList(id: id, input: input)
            if selectedTodoListID == id {
                applyDetail(updated)
            }
            await refreshSidebarMetadata()
            await loadTodoLists(preserveSelection: true)
            showToast("Updated “\(updated.title)”", isError: false)
            return true
        } catch {
            showToast("Failed to update list: \(error.localizedDescription)", isError: true)
            return false
        }
    }

    func togglePin(todoListID: Int64) async {
        do {
            let response = try await client.togglePin(id: todoListID)
            if var detail = currentDetail, detail.id == todoListID {
                detail.pinned = response.pinned
                detail.pinnedPosition = response.pinnedPosition
                applyDetail(detail)
            }
            await refreshSidebarMetadata()
            await loadTodoLists(preserveSelection: true)
            showToast(response.pinned ? "Pinned list" : "Unpinned list", isError: false)
        } catch {
            showToast("Failed to toggle pin: \(error.localizedDescription)", isError: true)
        }
    }

    func movePinnedTodoLists(from source: IndexSet, to destination: Int) async {
        guard canReorderCurrentList else { return }
        let previousLists = todoLists
        let previousPinned = pinnedTodoLists

        var updated = todoLists
        updated.move(fromOffsets: source, toOffset: destination)
        for index in updated.indices {
            updated[index].pinnedPosition = index
        }

        todoLists = updated
        pinnedTodoLists = updated

        let ids = updated.map(\.id)
        do {
            try await client.reorderPinned(ids: ids)
            showToast("Reordered pinned lists", isError: false)
        } catch {
            todoLists = previousLists
            pinnedTodoLists = previousPinned
            showToast("Failed to reorder pinned lists: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Deletion

    func confirmDelete() async {
        guard let target = pendingDelete else { return }
        pendingDelete = nil

        isMutating = true
        defer { isMutating = false }

        do {
            switch target {
            case .project(let project):
                try await client.deleteProject(id: project.id)
                if selectedScope == .project(id: project.id) {
                    selectedScope = .all
                }
                await refreshSidebarMetadata()
                await loadTodoLists(preserveSelection: true)
                showToast("Deleted project “\(project.name)”", isError: false)

            case .todoList(let list):
                try await client.deleteTodoList(id: list.id)
                if selectedTodoListID == list.id {
                    selectedTodoListID = nil
                    clearDetail()
                }
                if selectedScope == .pinnedTodoList(id: list.id) {
                    selectedScope = .all
                }
                await refreshSidebarMetadata()
                await loadTodoLists(preserveSelection: false)
                showToast("Deleted “\(list.title)”", isError: false)

            case .attachment(let todoListID, let attachment):
                try await client.deleteAttachment(todoListID: todoListID, attachmentID: attachment.id)
                await refreshAttachments(for: todoListID)
                await refreshSidebarMetadata()
                showToast("Deleted “\(attachment.filename)”", isError: false)
            }
        } catch {
            showToast("Delete failed: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Attachments

    func listAttachments(todoListID: Int64) async throws -> [Attachment] {
        try await client.listAttachments(todoListID: todoListID)
    }

    func uploadAttachments(todoListID: Int64, files: [UploadFile]) async throws -> [Attachment] {
        let updated = try await client.uploadAttachments(todoListID: todoListID, files: files)
        await refreshAttachments(for: todoListID)
        await refreshSidebarMetadata()
        showToast("Uploaded \(files.count) file\(files.count == 1 ? "" : "s")", isError: false)
        return updated
    }

    func deleteAttachment(todoListID: Int64, attachmentID: Int64) async throws {
        try await client.deleteAttachment(todoListID: todoListID, attachmentID: attachmentID)
        await refreshAttachments(for: todoListID)
        await refreshSidebarMetadata()
    }

    func downloadAttachment(_ attachment: Attachment) async throws -> URL {
        try await client.downloadAttachment(urlString: attachment.url, suggestedFilename: attachment.filename)
    }

    private func refreshAttachments(for todoListID: Int64) async {
        do {
            let attachments = try await client.listAttachments(todoListID: todoListID)
            if var detail = currentDetail, detail.id == todoListID {
                detail.attachments = attachments
                detail.attachmentsCount = attachments.count
                applyDetail(detail)
            }
            if let idx = todoLists.firstIndex(where: { $0.id == todoListID }) {
                todoLists[idx].attachmentsCount = attachments.count
            }
            if let idx = pinnedTodoLists.firstIndex(where: { $0.id == todoListID }) {
                pinnedTodoLists[idx].attachmentsCount = attachments.count
            }
        } catch {
            showToast("Failed to refresh attachments: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Toast

    func showToast(_ text: String, isError: Bool) {
        toastTask?.cancel()
        toast = ToastMessage(text: text, isError: isError)
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(isError ? 4 : 2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toast = nil
            }
        }
    }

    func dismissToast() {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) {
            toast = nil
        }
    }

    // MARK: - Private Helpers

    private func applyDetail(_ detail: TodoListDetail) {
        currentDetail = detail
        let items = ChecklistParser.parseItems(detail.body ?? "")
        checklistItems = items
        markdownBlocks = MarkdownBlockParser.parse(detail.body ?? "", checklistItems: items)
    }

    private func clearDetail() {
        currentDetail = nil
        checklistItems = []
        markdownBlocks = []
    }

    private func updateSummary(with updated: TodoList) {
        if let idx = todoLists.firstIndex(where: { $0.id == updated.id }) {
            todoLists[idx] = updated
        }
        if let idx = pinnedTodoLists.firstIndex(where: { $0.id == updated.id }) {
            pinnedTodoLists[idx] = updated
        }
    }
}
