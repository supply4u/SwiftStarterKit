import Foundation

/// Generates a Swift memberwise `init(...)` from selected stored properties.
public enum MemberwiseInitGenerator {
    public struct StoredProperty: Equatable {
        public let name: String
        public let type: String
        public let defaultValue: String?
    }

    /// Inserts a memberwise `init` immediately after `endLine` based on properties in `startLine...endLine`.
    /// Returns `nil` if no typed stored properties were found in the selection.
    public static func insertMemberwiseInit(
        in lines: [String],
        startLine: Int,
        endLine: Int
    ) -> [String]? {
        let stripped = lines.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
        guard !stripped.isEmpty else { return nil }

        let safeStart = max(0, min(startLine, stripped.count - 1))
        let safeEnd = max(safeStart, min(endLine, stripped.count - 1))

        let selectedLines = Array(stripped[safeStart...safeEnd])
        let properties = selectedLines.compactMap(parseStoredProperty)
        guard !properties.isEmpty else { return nil }

        let indentation = String(selectedLines.first?.prefix(while: { $0 == " " || $0 == "\t" }) ?? "")
        let isPublicType = detectPublicEnclosingType(in: stripped, before: safeStart)
        let initLines = renderInit(properties: properties, indentation: indentation, isPublic: isPublicType)

        var result = stripped
        result.insert(contentsOf: [""] + initLines, at: safeEnd + 1)
        return result.map { $0 + "\n" }
    }

    static func parseStoredProperty(from line: String) -> StoredProperty? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("//"),
              !trimmed.contains("{"),
              !trimmed.contains(" static "),
              !trimmed.hasPrefix("static ") else {
            return nil
        }

        let tokens = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard let keywordIndex = tokens.firstIndex(where: { $0 == "let" || $0 == "var" }),
              keywordIndex + 1 < tokens.count else {
            return nil
        }

        // Reconstruct everything after `let` / `var`
        let afterKeyword = tokens[(keywordIndex + 1)...].joined(separator: " ")
        guard let colonIdx = afterKeyword.firstIndex(of: ":") else {
            return nil
        }

        let name = String(afterKeyword[..<colonIdx]).trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
            return nil
        }

        let typeAndDefault = String(afterKeyword[afterKeyword.index(after: colonIdx)...])
        let parts = typeAndDefault.split(separator: "=", maxSplits: 1).map {
            $0.trimmingCharacters(in: .whitespaces)
        }

        let type = parts[0]
        guard !type.isEmpty else { return nil }
        let defaultValue = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil

        return StoredProperty(name: name, type: type, defaultValue: defaultValue)
    }

    private static func detectPublicEnclosingType(in lines: [String], before index: Int) -> Bool {
        var scan = min(index, lines.count - 1)
        while scan >= 0 {
            let trimmed = lines[scan].trimmingCharacters(in: .whitespaces)
            if trimmed.contains("struct ") || trimmed.contains("class ") || trimmed.contains("actor ") {
                return trimmed.hasPrefix("public ") || trimmed.hasPrefix("open ")
            }
            scan -= 1
        }
        return false
    }

    private static func renderInit(
        properties: [StoredProperty],
        indentation: String,
        isPublic: Bool
    ) -> [String] {
        let access = isPublic ? "public " : ""
        let params = properties.map { prop in
            if let defaultValue = prop.defaultValue {
                return "\(prop.name): \(prop.type) = \(defaultValue)"
            }
            return "\(prop.name): \(prop.type)"
        }

        var lines: [String] = []
        if params.count == 1 {
            lines.append("\(indentation)\(access)init(\(params[0])) {")
        } else {
            lines.append("\(indentation)\(access)init(")
            for (idx, param) in params.enumerated() {
                let suffix = idx == params.count - 1 ? "" : ","
                lines.append("\(indentation)    \(param)\(suffix)")
            }
            lines.append("\(indentation)) {")
        }

        for prop in properties {
            lines.append("\(indentation)    self.\(prop.name) = \(prop.name)")
        }
        lines.append("\(indentation)}")
        return lines
    }
}
