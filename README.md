# doer for iOS & iPadOS

![Platform](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS-0A84FF?style=flat-square)
![Swift](https://img.shields.io/badge/Swift-5%2B-F05138?style=flat-square&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0071E3?style=flat-square)
![Tests](https://img.shields.io/badge/tests-Swift%20Testing-34C759?style=flat-square)
[![Companion](https://img.shields.io/badge/companion-doer--tui-6E56CF?style=flat-square)](https://github.com/octopus-harness/doer-tui)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)

**Your Markdown-backed todo lists, natively on iPhone and iPad.**

**doer** is a fast, native SwiftUI companion app for your self-hosted [Doer](https://github.com/octopus-harness/doer) server—built as the mobile sibling to [`doer-tui`](https://github.com/octopus-harness/doer-tui). Connect directly to your Doer API (`/api/v1`) to browse, search, organize, edit, and check off tasks from anywhere on your local network, with zero local database sync headaches.

<!-- Screenshots
Replace this comment block with your iPhone & iPad screenshots when ready:
| iPhone | iPad |
| --- | --- |
| ![doer on iPhone](docs/screenshots/iphone.png) | ![doer on iPad](docs/screenshots/ipad.png) |
-->

---

## Built for iPhone & iPad

Designed to feel native at every screen size, not scaled up or squeezed down.

| iPhone | iPad |
| --- | --- |
| **Focused portrait flow** designed for quick one-handed triage and capture | **Adaptive 3-column workspace** (`NavigationSplitView`) with Sidebar, Lists, and Detail side by side |
| **Fast compact navigation**: re-selecting the active sidebar scope jumps straight to your content | **Desktop-class keyboard shortcuts** for creating lists, quick-adding tasks, editing, and pinning |
| **Swipe actions & pull-to-refresh** across sidebar, list, detail, and attachment views | **Drag-to-reorder pinned lists** and a responsive detail header that adapts cleanly to available width |
| **Quick photo & file capture** via `PhotosPicker` (up to 10 items) and multi-file upload | **Full-screen Markdown editor** with live `Edit` / `Preview` toggle and snippet toolbar |

---

## Key Features

- **Interactive Markdown Checklists**
  - Renders headings (`#`, `##`, `###`), checklists, fenced code blocks (```` ``` ```` / `~~~`), blockquotes, and text.
  - Toggle checkboxes inline while preserving your original indentation and bullet style (`-` or `*`) and ignoring checkboxes inside fenced code blocks.
  - At-a-glance progress badges (`completed/total done`) and quick copy actions for task text, titles, or raw Markdown.
- **Quick Add Task**
  - Append `- [ ] <task>` under any existing heading or create a new `## <Section>` at the bottom of a list without opening the full editor.
- **Full Markdown Editor**
  - Monospaced editor with **Edit** / **Preview** toggle, keyboard snippet toolbar (`- [ ]`, `##`, ```` ``` ````), and discard confirmation for unsaved changes.
- **Projects, Scopes & Search**
  - Browse **All**, **Pinned**, **Standalone**, or per-**Project** todo lists, plus a quick-access **Pinned** section in the sidebar.
  - Create, edit, and delete projects and todo lists via sheets, swipe actions, and context menus.
  - Drag to reorder pinned lists when viewing the **Pinned** scope with no active search query.
- **Attachments**
  - List, upload (multiple files or up to 10 photos/videos via `PhotosPicker`), preview with QuickLook, share/download, and delete attachments.
- **Polished Launch & Loading Experience**
  - Dedicated launch screen and bootstrap loader (`LaunchLoaderView`), plus list summary display while full detail loads.
- **Self-Hosted Endpoint Management**
  - Switch between `http://localhost:3000` (default), `http://localhost:3010`, or any custom HTTP/HTTPS host on your local network.
  - Built-in connection test (`GET /api/v1/stats`) and persistent saved hosts in `UserDefaults`.

---

## Quick Start

1. Open **Settings** (`Cmd + ,` on iPad, or tap the **Server** row in the sidebar).
2. Enter your Doer server URL (for example `http://localhost:3000` or your LAN host).
3. Tap **Test Connection**, save, and start browsing and checking off your Markdown lists.

---

## Keyboard Shortcuts

Ideal for iPad users with a hardware keyboard:

| Shortcut | Action |
| --- | --- |
| `Cmd + ,` | Open Settings |
| `Cmd + N` | New Todo List |
| `Cmd + Shift + A` | Quick Add Task (when viewing a list) |
| `Cmd + E` | Edit Markdown Body (when viewing a list) |
| `Cmd + P` | Pin / Unpin List (when viewing a list) |

---

## For Developers

### How It Relates to [`doer-tui`](https://github.com/octopus-harness/doer-tui)

Like [`doer-tui`](https://github.com/octopus-harness/doer-tui), this app is a thin client over the shared [Doer](https://github.com/octopus-harness/doer) backend rather than a standalone local database:

- **URL normalization** in `EndpointConfig.normalizeURL` mirrors `doer-tui/src/config.rs::normalize_url` (trims whitespace, defaults to `http://` when omitted, strips trailing slashes and a trailing `/api/v1` suffix).
- **List ordering** in `DoerModels.swift` matches `doer-tui` (pinned items first, then case-insensitive title, then ID).
- **Shared API surface** under `/api/v1` for stats, projects, todo lists, pinning/reordering, and attachments.

### Architecture & Tech Stack

- **State & Concurrency**: Swift's `@Observable` macro (`Observation`), `@MainActor` store (`DoerStore`), and `async`/`await` backed by an `actor`-isolated REST client (`DoerAPIClient`).
- **Targets**: `doer` (iPhone & iPad app, `com.macron1.io`) and `doerTests` (unit test bundle).
- **Markdown Engine**: Lightweight custom block parser (`MarkdownBlockParser`) paired with a surgical checklist parser/mutator (`ChecklistParser`).

### API Endpoints Used

| Method | Endpoint | Purpose |
| --- | --- | --- |
| `GET` | `/api/v1/stats` | Connection test & sidebar counts |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/v1/projects` | List, create, update, and delete projects |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/v1/todo_lists` | Paginated list/search (`q`, `project_id`, `scope`, `pinned`), fetch (`render_markdown=true`), create, update, and delete todo lists |
| `PATCH` | `/api/v1/todo_lists/:id/toggle_pin` | Toggle pin state |
| `PATCH` | `/api/v1/todo_lists/reorder_pinned` | Persist pinned list order |
| `GET` / `POST` / `DELETE` | `/api/v1/todo_lists/:id/attachments` | List, multipart upload (`files[]`), and delete attachments |

### Configuration

- **Default endpoint**: `http://localhost:3000`
- **Preset host**: `http://localhost:3010`
- **Local network HTTP**: `NSAllowsArbitraryLoads` is enabled in `doer/Info.plist` so plain HTTP LAN endpoints work without TLS.
- **Authentication**: Targets unauthenticated Doer API instances directly.

### Project Structure

```text
doer/
├── doer/
│   ├── MyApp.swift                   # App entry point
│   ├── ContentView.swift             # Root view injecting DoerStore
│   ├── Info.plist                    # ATS configuration for local HTTP hosts
│   ├── Models/
│   │   ├── DoerModels.swift          # API & domain models, sorting helpers
│   │   └── ScopeItem.swift           # Sidebar navigation scope enum
│   ├── Services/
│   │   ├── DoerAPIClient.swift       # Actor-based URLSession REST client
│   │   ├── EndpointConfig.swift      # URL normalization, validation, persistence
│   │   ├── ChecklistParser.swift     # Checklist parsing, toggling, section append
│   │   └── MarkdownBlockParser.swift # Lightweight Markdown block parser
│   ├── State/
│   │   └── DoerStore.swift           # @Observable @MainActor app state
│   └── Views/
│       ├── RootSplitView.swift       # 3-column split view, sheets, alerts, toasts
│       ├── LaunchLoaderView.swift    # Launch bootstrap loader view
│       ├── SidebarView.swift         # Scopes, projects, pinned lists, server status
│       ├── TodoListsView.swift       # Searchable list column & pinned reordering
│       ├── TodoListDetailView.swift  # Rendered Markdown & checklist toggling
│       ├── MarkdownEditorSheet.swift # Edit/Preview Markdown editor
│       ├── QuickAddTaskSheet.swift   # Append checklist items by section
│       ├── ProjectFormSheet.swift    # Create/edit project form
│       ├── TodoListFormSheet.swift   # Create/edit todo list form
│       ├── AttachmentsSheet.swift    # Upload, preview, share, delete attachments
│       ├── SettingsSheet.swift       # Server endpoint config & connection test
│       ├── ToastBanner.swift         # Transient status/error banner
│       └── Formatting.swift          # Display formatting helpers
└── doerTests/
    └── doerTests.swift               # Swift Testing unit tests
```

### Testing

Unit tests are written with the Swift **Testing** framework in `doerTests/doerTests.swift`, covering:

- `EndpointConfigTests` — URL normalization, validation, resolution, persistence
- `ChecklistParserTests` — parsing, code-block ignoring, toggling, section appending, heading extraction
- `DoerModelsTests` — request/response encoding and decoding

---

## License

This project is licensed under the [MIT License](LICENSE).
