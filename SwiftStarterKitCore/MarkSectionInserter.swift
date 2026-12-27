import Foundation

/// Inserts formatted `// MARK: -` section headers into Swift source buffers.
public enum MarkSectionInserter {
    /// Inserts or converts a `// MARK: -` header at the given selection range.
    /// - Returns: Updated lines and the line index of the inserted `MARK` header.
    public static func insertMark(
        in lines: [String],
        startLine: Int,
        startColumn: Int,
        endLine: Int,
        endColumn: Int
    ) -> (lines: [String], markLine: Int) {
        var stripped = lines.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
        if stripped.isEmpty {
            stripped = [""]
        }

        let safeStartLine = max(0, min(startLine, stripped.count - 1))
        let safeEndLine = max(safeStartLine, min(endLine, stripped.count - 1))

        let currentLine = stripped[safeStartLine]
        let indentation = String(currentLine.prefix(while: { $0 == " " || $0 == "\t" }))

        // If the user selected text on a single line, turn that selected text into the MARK title.
        if safeStartLine == safeEndLine && endColumn > startColumn {
            let chars = Array(currentLine)
            let lo = max(0, min(startColumn, chars.count))
            let hi = max(lo, min(endColumn, chars.count))
            let selected = String(chars[lo..<hi]).trimmingCharacters(in: .whitespaces)
            if !selected.isEmpty {
                stripped[safeStartLine] = "\(indentation)// MARK: - \(selected)"
                return (stripped.map { $0 + "\n" }, safeStartLine)
            }
        }

        let markLine = "\(indentation)// MARK: - <#Section Name#>"
        if currentLine.trimmingCharacters(in: .whitespaces).isEmpty {
            stripped[safeStartLine] = markLine
        } else {
            stripped.insert(markLine, at: safeStartLine)
        }
        return (stripped.map { $0 + "\n" }, safeStartLine)
    }
}
