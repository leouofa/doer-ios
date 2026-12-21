import Foundation

nonisolated enum MarkdownBlock: Identifiable, Hashable, Sendable {
    case heading(lineNumber: Int, level: Int, text: String)
    case checklist(lineNumber: Int, item: ChecklistItem)
    case codeBlock(startLine: Int, language: String?, code: String)
    case blockquote(lineNumber: Int, text: String)
    case text(lineNumber: Int, text: String)
    case spacer(lineNumber: Int)

    var id: String {
        switch self {
        case .heading(let line, _, _): return "h:\(line)"
        case .checklist(let line, _): return "c:\(line)"
        case .codeBlock(let line, _, _): return "code:\(line)"
        case .blockquote(let line, _): return "q:\(line)"
        case .text(let line, _): return "t:\(line)"
        case .spacer(let line): return "s:\(line)"
        }
    }
}

nonisolated enum MarkdownBlockParser {
    static func parse(_ markdown: String, checklistItems: [ChecklistItem]) -> [MarkdownBlock] {
        let lines = ChecklistParser.splitLines(markdown)
        guard !lines.isEmpty else { return [] }

        let itemsByLine = Dictionary(uniqueKeysWithValues: checklistItems.map { ($0.lineNumber, $0) })
        var blocks: [MarkdownBlock] = []
        var codeFenceStart: Int?
        var codeLanguage: String?
        var codeLines: [String] = []

        for (index, rawLine) in lines.enumerated() {
            let lineNumber = index + 1
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                if let start = codeFenceStart {
                    blocks.append(.codeBlock(startLine: start, language: codeLanguage, code: codeLines.joined(separator: "\n")))
                    codeFenceStart = nil
                    codeLanguage = nil
                    codeLines = []
                } else {
                    codeFenceStart = lineNumber
                    let fenceChars = trimmed.prefix(3)
                    let lang = trimmed.dropFirst(fenceChars.count).trimmingCharacters(in: .whitespaces)
                    codeLanguage = lang.isEmpty ? nil : lang
                }
                continue
            }

            if codeFenceStart != nil {
                codeLines.append(rawLine)
                continue
            }

            if let item = itemsByLine[lineNumber] {
                blocks.append(.checklist(lineNumber: lineNumber, item: item))
            } else if trimmed.hasPrefix("### ") {
                blocks.append(.heading(lineNumber: lineNumber, level: 3, text: String(trimmed.dropFirst(4))))
            } else if trimmed.hasPrefix("## ") {
                blocks.append(.heading(lineNumber: lineNumber, level: 2, text: String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix("# ") {
                blocks.append(.heading(lineNumber: lineNumber, level: 1, text: String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix(">") {
                let quote = trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
                blocks.append(.blockquote(lineNumber: lineNumber, text: quote))
            } else if trimmed.isEmpty {
                blocks.append(.spacer(lineNumber: lineNumber))
            } else {
                blocks.append(.text(lineNumber: lineNumber, text: rawLine))
            }
        }

        // Flush unclosed fenced code block gracefully
        if let start = codeFenceStart {
            blocks.append(.codeBlock(startLine: start, language: codeLanguage, code: codeLines.joined(separator: "\n")))
        }

        return blocks
    }
}
