import SwiftUI
import UIKit

struct TodoListDetailView: View {
    @Environment(DoerStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var loadedDetail: TodoListDetail? {
        guard let selectedID = store.selectedTodoListID,
              let detail = store.currentDetail,
              detail.id == selectedID else {
            return nil
        }
        return detail
    }

    private var activeSummary: TodoList? {
        loadedDetail?.asTodoList ?? store.selectedTodoListSummary
    }

    var body: some View {
        let detail = loadedDetail
        let summary = activeSummary

        Group {
            if let summary {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        headerView(for: summary, detail: detail)

                        Divider()

                        if let detail {
                            detailBodyView(for: detail)
                        } else {
                            ProgressView("Loading list…")
                                .frame(maxWidth: .infinity)
                                .padding(.top, 36)
                        }
                    }
                    .padding()
                    .frame(maxWidth: 820, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .refreshable {
                    await store.loadDetail(id: summary.id)
                }
            } else if store.isLoadingDetail {
                ProgressView("Loading list…")
            } else {
                ContentUnavailableView(
                    "Select a Todo List",
                    systemImage: "sidebar.left",
                    description: Text("Choose a list from the sidebar to view and toggle its checklist items.")
                )
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let summary {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        if let detail {
                            store.presentedSheet = .quickAddTask(detail)
                        }
                    } label: {
                        Label("Add Task", systemImage: "plus.circle")
                    }
                    .disabled(detail == nil)
                    .keyboardShortcut("a", modifiers: [.command, .shift])

                    Button {
                        if let detail {
                            store.editingMarkdownDetail = detail
                        }
                    } label: {
                        Label("Edit Body", systemImage: "square.and.pencil")
                    }
                    .disabled(detail == nil)
                    .keyboardShortcut("e", modifiers: .command)
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        Task { await store.togglePin(todoListID: summary.id) }
                    } label: {
                        Label(summary.pinned ? "Unpin" : "Pin", systemImage: summary.pinned ? "star.fill" : "star")
                    }
                    .tint(summary.pinned ? .yellow : nil)
                    .accessibilityLabel(summary.pinned ? "Unpin list" : "Pin list")
                    .keyboardShortcut("p", modifiers: .command)

                    Button {
                        store.presentedSheet = .attachments(todoListID: summary.id, title: summary.title)
                    } label: {
                        Label("Attachments", systemImage: "paperclip")
                    }

                    Menu {
                        Button {
                            store.presentedSheet = .editTodoList(summary)
                        } label: {
                            Label("Edit Title & Project", systemImage: "slider.horizontal.3")
                        }

                        Divider()

                        Button {
                            UIPasteboard.general.string = summary.title
                            store.showToast("Copied title", isError: false)
                        } label: {
                            Label("Copy Title", systemImage: "doc.on.doc")
                        }

                        Button {
                            if let detail {
                                UIPasteboard.general.string = detail.body ?? ""
                                store.showToast("Copied Markdown body", isError: false)
                            }
                        } label: {
                            Label("Copy Markdown", systemImage: "text.alignleft")
                        }
                        .disabled(detail == nil)

                        Divider()

                        Button(role: .destructive) {
                            store.pendingDelete = .todoList(summary)
                        } label: {
                            Label("Delete List", systemImage: "trash")
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func detailBodyView(for detail: TodoListDetail) -> some View {
        if (detail.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ContentUnavailableView {
                Label("Empty List", systemImage: "checklist.unchecked")
            } description: {
                Text("Add a task or edit the Markdown body to start tracking items.")
            } actions: {
                VStack(spacing: 12) {
                    Button {
                        store.presentedSheet = .quickAddTask(detail)
                    } label: {
                        Text("Add Task")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)

                    Button {
                        store.editingMarkdownDetail = detail
                    } label: {
                        Text("Edit Markdown")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }
                .controlSize(.large)
                .frame(width: 240)
            }
            .padding(.top, 24)
        } else {
            MarkdownContentView(
                blocks: store.markdownBlocks,
                onToggleChecklist: { index in
                    Task { await store.toggleChecklistItem(at: index) }
                },
                onCopyTask: { text in
                    UIPasteboard.general.string = text
                    store.showToast("Copied task", isError: false)
                }
            )
        }
    }

    private func headerView(for summary: TodoList, detail: TodoListDetail?) -> some View {
        Group {
            if horizontalSizeClass == .compact {
                VStack(alignment: .leading, spacing: 8) {
                    noteTitleView(summary.title)
                    metadataBadgesScrollView(for: summary, detail: detail)
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    noteTitleView(summary.title)
                        .frame(maxWidth: 360, alignment: .leading)
                    metadataBadgesScrollView(for: summary, detail: detail)
                }
            }
        }
    }

    private func noteTitleView(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .lineLimit(1)
            .truncationMode(.tail)
    }

    private func metadataBadgesScrollView(for summary: TodoList, detail: TodoListDetail?) -> some View {
        let progress = ChecklistParser.progress(detail?.body ?? summary.body ?? "")

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Label(summary.projectName ?? "Standalone", systemImage: summary.projectName == nil ? "doc.text" : "folder")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.purple.opacity(0.14), in: .capsule)
                    .foregroundStyle(.purple)

                if progress.total > 0 {
                    let doneColor: Color = progress.completed == progress.total ? .green : (progress.completed > 0 ? .orange : .secondary)
                    Label("\(progress.completed)/\(progress.total) done", systemImage: progress.completed == progress.total ? "checkmark.circle.fill" : "circle.dashed")
                        .font(.caption.monospacedDigit().weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(doneColor.opacity(0.14), in: .capsule)
                        .foregroundStyle(doneColor)
                }

                Button {
                    store.presentedSheet = .attachments(todoListID: summary.id, title: summary.title)
                } label: {
                    Label("\(summary.attachmentsCount) file\(summary.attachmentsCount == 1 ? "" : "s")", systemImage: "paperclip")
                        .font(.caption.monospacedDigit().weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.14), in: .capsule)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)

                Label(Formatting.dateTimeCompact(summary.updatedAt), systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

struct MarkdownContentView: View {
    let blocks: [MarkdownBlock]
    let onToggleChecklist: ((Int) -> Void)?
    let onCopyTask: ((String) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    inlineMarkdownText(text)
                        .font(headingFont(for: level))
                        .fontWeight(.bold)
                        .foregroundStyle(level == 1 ? Color.accentColor : (level == 2 ? Color.teal : Color.primary))
                        .padding(.top, level == 1 ? 10 : 6)

                case .checklist(_, let item):
                    checklistRow(item)

                case .codeBlock(_, let language, let code):
                    VStack(alignment: .leading, spacing: 4) {
                        if let language {
                            Text(language.uppercased())
                                .font(.caption2.monospaced().weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(.callout, design: .monospaced))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 10))
                    .padding(.vertical, 4)

                case .blockquote(_, let text):
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.purple.opacity(0.6))
                            .frame(width: 3)
                        inlineMarkdownText(text)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                case .text(_, let text):
                    inlineMarkdownText(text)
                        .font(.body)
                        .textSelection(.enabled)

                case .spacer:
                    Color.clear.frame(height: 6)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func checklistRow(_ item: ChecklistItem) -> some View {
        let indentLevel = min(item.indent.count / 2, 5)

        return HStack(alignment: .top, spacing: 10) {
            if indentLevel > 0 {
                Spacer()
                    .frame(width: CGFloat(indentLevel) * 18)
            }

            Button {
                onToggleChecklist?(item.index)
            } label: {
                Image(systemName: item.completed ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.completed ? Color.green : Color.accentColor)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .disabled(onToggleChecklist == nil)
            .accessibilityLabel(item.completed ? "Mark incomplete: \(item.text)" : "Mark complete: \(item.text)")

            inlineMarkdownText(item.text)
                .font(.body)
                .strikethrough(item.completed)
                .foregroundStyle(item.completed ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
                .contentShape(Rectangle())
                .onTapGesture {
                    onToggleChecklist?(item.index)
                }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(Color(.secondarySystemBackground).opacity(0.45), in: .rect(cornerRadius: 8))
        .contextMenu {
            if let onToggleChecklist {
                Button {
                    onToggleChecklist(item.index)
                } label: {
                    Label(item.completed ? "Mark Incomplete" : "Mark Complete", systemImage: item.completed ? "circle" : "checkmark.circle")
                }
            }
            if let onCopyTask {
                Button {
                    onCopyTask(item.text)
                } label: {
                    Label("Copy Task", systemImage: "doc.on.doc")
                }
            }
        }
    }

    private func headingFont(for level: Int) -> Font {
        switch level {
        case 1: return .title2
        case 2: return .title3
        default: return .headline
        }
    }

    private func inlineMarkdownText(_ raw: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
        }
        return Text(raw)
    }
}

