import Foundation

/// Tri-state field for PATCH/POST JSON payloads where explicit `null` differs from omitting the key.
nonisolated enum NullableField<T: Encodable & Sendable>: Sendable {
    case omit
    case null
    case value(T)
}

nonisolated struct Stats: Codable, Equatable, Sendable {
    var totalTodoLists: Int
    var standaloneTodoLists: Int
    var pinnedTodoLists: Int
    var totalProjects: Int
    var totalAttachments: Int

    enum CodingKeys: String, CodingKey {
        case totalTodoLists = "total_todo_lists"
        case standaloneTodoLists = "standalone_todo_lists"
        case pinnedTodoLists = "pinned_todo_lists"
        case totalProjects = "total_projects"
        case totalAttachments = "total_attachments"
    }

    init(
        totalTodoLists: Int = 0,
        standaloneTodoLists: Int = 0,
        pinnedTodoLists: Int = 0,
        totalProjects: Int = 0,
        totalAttachments: Int = 0
    ) {
        self.totalTodoLists = totalTodoLists
        self.standaloneTodoLists = standaloneTodoLists
        self.pinnedTodoLists = pinnedTodoLists
        self.totalProjects = totalProjects
        self.totalAttachments = totalAttachments
    }
}

nonisolated struct Project: Codable, Identifiable, Hashable, Sendable {
    let id: Int64
    var name: String
    var description: String?
    var todoListsCount: Int
    var createdAt: String?
    var updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case todoListsCount = "todo_lists_count"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(
        id: Int64,
        name: String,
        description: String? = nil,
        todoListsCount: Int = 0,
        createdAt: String? = nil,
        updatedAt: String? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.todoListsCount = todoListsCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int64.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        todoListsCount = try container.decodeIfPresent(Int.self, forKey: .todoListsCount) ?? 0
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }
}

nonisolated struct ProjectInput: Encodable, Sendable {
    var name: String
    var description: String?

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        if let description {
            try container.encode(description, forKey: .description)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case description
    }
}

nonisolated struct ProjectEnvelope: Encodable, Sendable {
    let project: ProjectInput
}

nonisolated struct TodoList: Codable, Identifiable, Hashable, Sendable {
    let id: Int64
    var projectID: Int64?
    var projectName: String?
    var title: String
    var body: String?
    var pinned: Bool
    var pinnedPosition: Int?
    var attachmentsCount: Int
    var createdAt: String?
    var updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case projectID = "project_id"
        case projectName = "project_name"
        case title
        case body
        case pinned
        case pinnedPosition = "pinned_position"
        case attachmentsCount = "attachments_count"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(
        id: Int64,
        projectID: Int64? = nil,
        projectName: String? = nil,
        title: String,
        body: String? = nil,
        pinned: Bool = false,
        pinnedPosition: Int? = nil,
        attachmentsCount: Int = 0,
        createdAt: String? = nil,
        updatedAt: String? = nil
    ) {
        self.id = id
        self.projectID = projectID
        self.projectName = projectName
        self.title = title
        self.body = body
        self.pinned = pinned
        self.pinnedPosition = pinnedPosition
        self.attachmentsCount = attachmentsCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int64.self, forKey: .id)
        projectID = try container.decodeIfPresent(Int64.self, forKey: .projectID)
        projectName = try container.decodeIfPresent(String.self, forKey: .projectName)
        title = try container.decode(String.self, forKey: .title)
        body = try container.decodeIfPresent(String.self, forKey: .body)
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        pinnedPosition = try container.decodeIfPresent(Int.self, forKey: .pinnedPosition)
        attachmentsCount = try container.decodeIfPresent(Int.self, forKey: .attachmentsCount) ?? 0
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }
}

nonisolated struct TodoListDetail: Codable, Identifiable, Hashable, Sendable {
    let id: Int64
    var projectID: Int64?
    var projectName: String?
    var title: String
    var body: String?
    var pinned: Bool
    var pinnedPosition: Int?
    var attachmentsCount: Int
    var createdAt: String?
    var updatedAt: String?
    var renderedHTML: String?
    var attachments: [Attachment]

    enum CodingKeys: String, CodingKey {
        case id
        case projectID = "project_id"
        case projectName = "project_name"
        case title
        case body
        case pinned
        case pinnedPosition = "pinned_position"
        case attachmentsCount = "attachments_count"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case renderedHTML = "rendered_html"
        case attachments
    }

    init(
        id: Int64,
        projectID: Int64? = nil,
        projectName: String? = nil,
        title: String,
        body: String? = nil,
        pinned: Bool = false,
        pinnedPosition: Int? = nil,
        attachmentsCount: Int = 0,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        renderedHTML: String? = nil,
        attachments: [Attachment] = []
    ) {
        self.id = id
        self.projectID = projectID
        self.projectName = projectName
        self.title = title
        self.body = body
        self.pinned = pinned
        self.pinnedPosition = pinnedPosition
        self.attachmentsCount = attachmentsCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.renderedHTML = renderedHTML
        self.attachments = attachments
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int64.self, forKey: .id)
        projectID = try container.decodeIfPresent(Int64.self, forKey: .projectID)
        projectName = try container.decodeIfPresent(String.self, forKey: .projectName)
        title = try container.decode(String.self, forKey: .title)
        body = try container.decodeIfPresent(String.self, forKey: .body)
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        pinnedPosition = try container.decodeIfPresent(Int.self, forKey: .pinnedPosition)
        attachmentsCount = try container.decodeIfPresent(Int.self, forKey: .attachmentsCount) ?? 0
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
        renderedHTML = try container.decodeIfPresent(String.self, forKey: .renderedHTML)
        attachments = try container.decodeIfPresent([Attachment].self, forKey: .attachments) ?? []
    }

    var asTodoList: TodoList {
        TodoList(
            id: id,
            projectID: projectID,
            projectName: projectName,
            title: title,
            body: body,
            pinned: pinned,
            pinnedPosition: pinnedPosition,
            attachmentsCount: attachmentsCount,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

nonisolated struct TodoListInput: Encodable, Sendable {
    var title: String
    var body: String?
    var projectID: NullableField<Int64>
    var pinned: Bool?

    init(
        title: String,
        body: String? = nil,
        projectID: NullableField<Int64> = .omit,
        pinned: Bool? = nil
    ) {
        self.title = title
        self.body = body
        self.projectID = projectID
        self.pinned = pinned
    }

    enum CodingKeys: String, CodingKey {
        case title
        case body
        case projectID = "project_id"
        case pinned
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        if let body {
            try container.encode(body, forKey: .body)
        }
        switch projectID {
        case .omit:
            break
        case .null:
            try container.encodeNil(forKey: .projectID)
        case .value(let value):
            try container.encode(value, forKey: .projectID)
        }
        if let pinned {
            try container.encode(pinned, forKey: .pinned)
        }
    }
}

nonisolated struct TodoListEnvelope: Encodable, Sendable {
    let todoList: TodoListInput

    enum CodingKeys: String, CodingKey {
        case todoList = "todo_list"
    }
}

nonisolated struct ReorderPinnedPayload: Encodable, Sendable {
    let todoListIDs: [Int64]

    enum CodingKeys: String, CodingKey {
        case todoListIDs = "todo_list_ids"
    }
}

nonisolated struct Attachment: Codable, Identifiable, Hashable, Sendable {
    let id: Int64
    var filename: String
    var contentType: String?
    var byteSize: Int64
    var createdAt: String?
    var url: String

    enum CodingKeys: String, CodingKey {
        case id
        case filename
        case contentType = "content_type"
        case byteSize = "byte_size"
        case createdAt = "created_at"
        case url
    }

    init(
        id: Int64,
        filename: String,
        contentType: String? = nil,
        byteSize: Int64 = 0,
        createdAt: String? = nil,
        url: String
    ) {
        self.id = id
        self.filename = filename
        self.contentType = contentType
        self.byteSize = byteSize
        self.createdAt = createdAt
        self.url = url
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int64.self, forKey: .id)
        filename = try container.decode(String.self, forKey: .filename)
        contentType = try container.decodeIfPresent(String.self, forKey: .contentType)
        byteSize = try container.decodeIfPresent(Int64.self, forKey: .byteSize) ?? 0
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        url = try container.decode(String.self, forKey: .url)
    }
}

nonisolated struct AttachmentsResponse: Codable, Sendable {
    var status: String?
    var attachments: [Attachment]
}

nonisolated struct PaginationMeta: Codable, Sendable {
    var limit: Int
    var offset: Int
    var totalCount: Int

    enum CodingKeys: String, CodingKey {
        case limit
        case offset
        case totalCount = "total_count"
    }
}

nonisolated struct PaginatedProjects: Codable, Sendable {
    var projects: [Project]
    var meta: PaginationMeta
}

nonisolated struct PaginatedTodoLists: Codable, Sendable {
    var todoLists: [TodoList]
    var meta: PaginationMeta

    enum CodingKeys: String, CodingKey {
        case todoLists = "todo_lists"
        case meta
    }
}

nonisolated struct TogglePinResponse: Codable, Sendable {
    var status: String
    var pinned: Bool
    var pinnedPosition: Int?
    var todoList: TodoList

    enum CodingKeys: String, CodingKey {
        case status
        case pinned
        case pinnedPosition = "pinned_position"
        case todoList = "todo_list"
    }
}

nonisolated struct StatusOkResponse: Codable, Sendable {
    var status: String
    var message: String?
}

nonisolated struct ApiErrorResponse: Codable, Sendable {
    var error: String
    var details: [String]?
}

nonisolated enum TodoListSorting {
    /// Matches doer-tui ordering: pinned items first, then case-insensitive title, then id.
    static func sortedStandard(_ lists: [TodoList]) -> [TodoList] {
        lists.sorted { lhs, rhs in
            if lhs.pinned != rhs.pinned {
                return lhs.pinned && !rhs.pinned
            }
            let lhsLower = lhs.title.lowercased()
            let rhsLower = rhs.title.lowercased()
            if lhsLower != rhsLower {
                return lhsLower < rhsLower
            }
            if lhs.title != rhs.title {
                return lhs.title < rhs.title
            }
            return lhs.id < rhs.id
        }
    }

    /// Honors server `pinned_position` ordering so drag-to-reorder visually persists.
    static func sortedPinned(_ lists: [TodoList]) -> [TodoList] {
        lists.sorted { lhs, rhs in
            switch (lhs.pinnedPosition, rhs.pinnedPosition) {
            case let (l?, r?) where l != r:
                return l < r
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                let lhsLower = lhs.title.lowercased()
                let rhsLower = rhs.title.lowercased()
                if lhsLower != rhsLower {
                    return lhsLower < rhsLower
                }
                return lhs.id < rhs.id
            }
        }
    }
}
