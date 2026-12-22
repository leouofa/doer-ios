# doer (iOS / iPadOS)

A native SwiftUI companion app for **Doer**, just like `doer-tui` is the terminal companion app. It connects directly to an unauthenticated Doer server API (`/api/v1`) so you can browse, search, edit, and check off your Markdown-backed todo lists from iPhone and iPad.

## How It Relates to `doer-tui`

Like `doer-tui`, this app is a thin client over the same Doer backend rather than a standalone local database:

- **URL normalization** in `EndpointConfig.normalizeURL` mirrors `doer-tui/src/config.rs::normalize_url` (trims whitespace, defaults to `http://` when omitted, strips trailing slashes and a trailing `/api/v1` suffix).
- **List ordering** in `DoerModels.swift` matches `doer-tui` (pinned items first, then case-insensitive title, then ID).
- **Shared API surface** under `/api/v1` for stats, projects, todo lists, pinning/reordering, and attachments.

## Features

- **Adaptive 3-column layout** using `NavigationSplitView` (sidebar, list view, and detail view).
- **Scopes & Organization**: Browse **All**, **Pinned**, **Standalone**, or per-**Project** todo lists, plus a quick-access **Pinned** section in the sidebar.
- **Projects & Lists CRUD**: Create, edit, and delete projects and todo lists via sheets, swipe actions, and context menus.
- **Pinned Reordering**: Pin/unpin lists and drag to reorder them when viewing the **Pinned** scope with no active search query.
- **Search & Refresh**: Filter todo lists by query and pull to refresh across sidebar, list, detail, and attachment views.
- **Interactive Markdown Checklists**:
  - Renders headings (`#`, `##`, `###`), checklists, fenced code blocks (```` ``` ```` / `~~~`), blockquotes, and text.
  - Toggle checkboxes inline while preserving original indentation and bullet style (`-` or `*`) and ignoring checkboxes inside fenced code blocks.
  - Progress badges (`completed/total done`) and quick copy actions for task text, title, or raw Markdown.
- **Quick Add Task**: Append `- [ ] <task>` under an existing heading or create a new `## <Section>` heading at the bottom of a list.
- **Markdown Editor**: Full-screen editor with **Edit** / **Preview** toggle, monospaced font, keyboard snippet toolbar (`- [ ]`, `##`, ```` ``` ````), and discard confirmation for unsaved changes.
- **Attachments**: List, upload (multiple files or up to 10 photos/videos via `PhotosPicker`), preview with QuickLook, share/download, and delete attachments.
- **Configurable Server Endpoint**: Switch between `http://localhost:3000` (default), `http://localhost:3010`, or any custom HTTP/HTTPS host on your local network. Includes a connection test (`GET /api/v1/stats`) and persists saved hosts in `UserDefaults`.

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Cmd + ,` | Open Settings |
| `Cmd + N` | New Todo List |
| `Cmd + Shift + A` | Quick Add Task (when viewing a list) |
| `Cmd + E` | Edit Markdown Body (when viewing a list) |
| `Cmd + P` | Pin / Unpin List (when viewing a list) |

## API Endpoints Used

| Method | Endpoint | Purpose |
| --- | --- | --- |
| `GET` | `/api/v1/stats` | Connection test & sidebar counts |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/v1/projects` | List, create, update, and delete projects |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/v1/todo_lists` | Paginated list/search (`q`, `project_id`, `scope`, `pinned`), fetch (`render_markdown=true`), create, update, and delete todo lists |
| `PATCH` | `/api/v1/todo_lists/:id/toggle_pin` | Toggle pin state |
| `PATCH` | `/api/v1/todo_lists/reorder_pinned` | Persist pinned list order |
| `GET` / `POST` / `DELETE` | `/api/v1/todo_lists/:id/attachments` | List, multipart upload (`files[]`), and delete attachments |

## Configuration

- **Default endpoint**: `http://localhost:3000`
- **Preset host**: `http://localhost:3010`
- **Local network HTTP**: `NSAllowsArbitraryLoads` is enabled in `doer/Info.plist` so plain HTTP LAN endpoints work without TLS.
- **Authentication**: Targets unauthenticated Doer API instances directly.

Open **Settings** (`Cmd + ,` or the Server row in the sidebar) to enter your server host, run **Test Connection**, and save.

## Project Structure

```text
doer/
├── doer/
│   ├── MyApp.swift                  # App entry point
│   ├── ContentView.swift            # Root view injecting DoerStore
│   ├── Info.plist                   # ATS configuration for local HTTP hosts
│   ├── Models/
│   │   ├── DoerModels.swift         # API & domain models, sorting helpers
│   │   └── ScopeItem.swift          # Sidebar navigation scope enum
│   ├── Services/
│   │   ├── DoerAPIClient.swift      # Actor-based URLSession REST client
│   │   ├── EndpointConfig.swift     # URL normalization, validation, persistence
│   │   ├── ChecklistParser.swift    # Checklist parsing, toggling, section append
│   │   └── MarkdownBlockParser.swift# Lightweight Markdown block parser
│   ├── State/
│   │   └── DoerStore.swift          # @Observable @MainActor app state
│   └── Views/
│       ├── RootSplitView.swift      # 3-column split view, sheets, alerts, toasts
│       ├── SidebarView.swift        # Scopes, projects, pinned lists, server status
│       ├── TodoListsView.swift      # Searchable list column & pinned reordering
│       ├── TodoListDetailView.swift # Rendered Markdown & checklist toggling
│       ├── MarkdownEditorSheet.swift# Edit/Preview Markdown editor
│       ├── QuickAddTaskSheet.swift  # Append checklist items by section
│       ├── ProjectFormSheet.swift   # Create/edit project form
│       ├── TodoListFormSheet.swift  # Create/edit todo list form
│       ├── AttachmentsSheet.swift   # Upload, preview, share, delete attachments
│       ├── SettingsSheet.swift      # Server endpoint config & connection test
│       ├── ToastBanner.swift        # Transient status/error banner
│       └── Formatting.swift         # Display formatting helpers
└── doerTests/
    └── doerTests.swift              # Swift Testing unit tests
```

## Architecture & Testing

- **State & Concurrency**: Uses Swift's `@Observable` macro (`Observation`) and `async`/`await` with an `actor`-isolated API client (`DoerAPIClient`).
- **Targets**: `doer` (iPhone & iPad application, `com.macron1.io`) and `doerTests` (unit test bundle).
- **Tests**: Written with the Swift **Testing** framework in `doerTests/doerTests.swift`, covering:
  - `EndpointConfigTests` (URL normalization, validation, resolution, persistence)
  - `ChecklistParserTests` (parsing, code-block ignoring, toggling, section appending, heading extraction)
  - `DoerModelsTests` (request/response encoding and decoding)
