import Foundation

nonisolated struct ChecklistItem: Identifiable, Hashable, Sendable {
    var id: Int { index }
    let index: Int
    let lineNumber: Int
    let completed: Bool
    let text: String
    let indent: String
    let bullet: String
    let raw: String
}

nonisolated enum ChecklistParser {
    /// Splits markdown into lines without losing trailing empty line semantics via `hasSuffix("\n")`.
    static func splitLines(_ markdown: String) -> [String] {
        guard !markdown.isEmpty else { return [] }
        var lines = markdown.components(separatedBy: "\n")
        if markdown.hasSuffix("\n"), lines.last == "" {
            lines.removeLast()
        }
        return lines
    }

    private static func parseChecklistLine(_ line: String) -> (indent: String, bullet: String, completed: Bool, text: String)? {
        guard let firstNonSpaceIdx = line.firstIndex(where: { !$0.isWhitespace }) else {
            return nil
        }

        let indent = String(line[..<firstNonSpaceIdx])
        let trimmedStart = line[firstNonSpaceIdx...]

        let bullet: String
        let afterBullet: Substring
        if trimmedStart.hasPrefix("- ") {
            bullet = "- "
            afterBullet = trimmedStart.dropFirst(2)
        } else if trimmedStart.hasPrefix("* ") {
            bullet = "* "
            afterBullet = trimmedStart.dropFirst(2)
        } else {
            return nil
        }

        guard afterBullet.count >= 3, afterBullet.hasPrefix("[") else {
            return nil
        }

        let markIndex = afterBullet.index(after: afterBullet.startIndex)
        let closeIndex = afterBullet.index(after: markIndex)
        let mark = afterBullet[markIndex]
        guard afterBullet[closeIndex] == "]" else {
            return nil
        }

        let completed: Bool
        switch mark {
        case "x", "X":
            completed = true
        case " ":
            completed = false
        default:
            return nil
        }

        let remainderStart = afterBullet.index(after: closeIndex)
        let remainder = afterBullet[remainderStart...]
        let taskText = remainder.hasPrefix(" ") ? String(remainder.dropFirst()) : String(remainder)

        return (indent, bullet, completed, taskText)
    }

    static func parseItems(_ markdown: String) -> [ChecklistItem] {
        let lines = splitLines(markdown)
        var items: [ChecklistItem] = []
        var nextIndex = 0
        var inCodeBlock = false

        for (lineIdx, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            if inCodeBlock {
                continue
            }

            if let parsed = parseChecklistLine(rawLine) {
                items.append(
                    ChecklistItem(
                        index: nextIndex,
                        lineNumber: lineIdx + 1,
                        completed: parsed.completed,
                        text: parsed.text,
                        indent: parsed.indent,
                        bullet: parsed.bullet,
                        raw: rawLine
                    )
                )
                nextIndex += 1
            }
        }

        return items
    }

    static func progress(_ markdown: String) -> (completed: Int, total: Int) {
        let items = parseItems(markdown)
        let completed = items.filter(\.completed).count
        return (completed, items.count)
    }

    static func toggleItem(in markdown: String, at targetIndex: Int) -> (markdown: String, item: ChecklistItem)? {
        let items = parseItems(markdown)
        guard let target = items.first(where: { $0.index == targetIndex }) else {
            return nil
        }

        var lines = splitLines(markdown)
        let lineIdx = target.lineNumber - 1
        guard lineIdx >= 0 && lineIdx < lines.count else {
            return nil
        }

        let currentLine = lines[lineIdx]
        guard let firstNonSpaceIdx = currentLine.firstIndex(where: { !$0.isWhitespace }) else {
            return nil
        }
        let indent = String(currentLine[..<firstNonSpaceIdx])
        let trimmedStart = currentLine[firstNonSpaceIdx...]
        let bullet = trimmedStart.hasPrefix("- ") ? "- " : "* "
        let afterBullet = trimmedStart.dropFirst(bullet.count)
        guard afterBullet.count >= 3, afterBullet.hasPrefix("[") else {
            return nil
        }

        let markIndex = afterBullet.index(after: afterBullet.startIndex)
        let closeIndex = afterBullet.index(after: markIndex)
        guard afterBullet[closeIndex] == "]" else {
            return nil
        }

        let newCompleted = !target.completed
        let newMark = newCompleted ? "x" : " "
        let textAfter = afterBullet[afterBullet.index(after: closeIndex)...]
        let replacedLine = "\(indent)\(bullet)[\(newMark)]\(textAfter)"
        lines[lineIdx] = replacedLine

        var updatedMarkdown = lines.joined(separator: "\n")
        if markdown.hasSuffix("\n") {
            updatedMarkdown.append("\n")
        }

        let updatedItem = ChecklistItem(
            index: target.index,
            lineNumber: target.lineNumber,
            completed: newCompleted,
            text: target.text,
            indent: target.indent,
            bullet: target.bullet,
            raw: replacedLine
        )

        return (updatedMarkdown, updatedItem)
    }

    static func normalizeTaskLine(_ taskText: String) -> String {
        let trimmed = taskText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("- [ ]") || trimmed.hasPrefix("- [x]") || trimmed.hasPrefix("- [X]") {
            return trimmed
        }
        if trimmed.hasPrefix("[ ]") || trimmed.hasPrefix("[x]") || trimmed.hasPrefix("[X]") {
            return "- \(trimmed)"
        }
        return "- [ ] \(trimmed)"
    }

    static func appendToChecklist(
        currentMarkdown: String,
        items: [String],
        sectionHeader: String? = nil
    ) -> String {
        let nonEmptyItems = items
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !nonEmptyItems.isEmpty else {
            return currentMarkdown
        }

        let normalized = nonEmptyItems.map(normalizeTaskLine)
        let itemsBlock = normalized.joined(separator: "\n")
        var lines = splitLines(currentMarkdown)

        if let rawHeader = sectionHeader?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawHeader.isEmpty {
            let headerClean = rawHeader.lowercased()
            let headerWithHashes = headerClean.hasPrefix("#") ? headerClean : "## \(headerClean)"

            let headerIndex = lines.firstIndex { line in
                let candidate = line.trimmingCharacters(in: .whitespaces).lowercased()
                return candidate == headerClean
                    || candidate == headerWithHashes
                    || candidate == "# \(headerClean)"
                    || candidate == "### \(headerClean)"
            }

            if let idx = headerIndex {
                var insertIdx = lines.count
                for i in (idx + 1)..<lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("#") {
                        insertIdx = i
                        break
                    }
                }

                while insertIdx > idx + 1 && lines[insertIdx - 1].trimmingCharacters(in: .whitespaces).isEmpty {
                    insertIdx -= 1
                }

                lines.insert(contentsOf: normalized, at: insertIdx)
                var out = lines.joined(separator: "\n")
                if currentMarkdown.hasSuffix("\n") {
                    out.append("\n")
                }
                return out
            }

            let formattedHeader = rawHeader.hasPrefix("#") ? rawHeader : "## \(rawHeader)"
            let base = currentMarkdown.trimmingCharacters(in: .whitespacesAndNewlines)
            if base.isEmpty {
                return "\(formattedHeader)\n\(itemsBlock)\n"
            }
            return "\(base)\n\n\(formattedHeader)\n\(itemsBlock)\n"
        }

        let base = currentMarkdown.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty {
            return "\(itemsBlock)\n"
        }
        return "\(base)\n\(itemsBlock)\n"
    }

    /// Returns unique section heading labels (without leading `#` markers) for Quick Add suggestions.
    static func extractHeadings(_ markdown: String) -> [String] {
        var headings: [String] = []
        var seen = Set<String>()
        var inCodeBlock = false

        for rawLine in splitLines(markdown) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            if inCodeBlock { continue }

            guard trimmed.hasPrefix("#") else { continue }
            let withoutHashes = trimmed.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
            guard !withoutHashes.isEmpty else { continue }
            let key = withoutHashes.lowercased()
            if seen.insert(key).inserted {
                headings.append(withoutHashes)
            }
        }
        return headings
    }
}
