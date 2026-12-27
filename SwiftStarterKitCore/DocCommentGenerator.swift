import Foundation

/// Generates Swift `///` documentation comment blocks for declarations.
public enum DocCommentGenerator {
    /// Inserts a doc comment above the declaration at or just after `lineIndex`.
    /// Returns the updated lines and the line index of the first inserted comment, or `nil` if no declaration was found.
    public static func insertDocComment(
        in lines: [String],
        at lineIndex: Int,
        settings: ExtensionSettings = ExtensionSettings()
    ) -> (lines: [String], insertedLine: Int)? {
        let stripped = lines.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
        guard !stripped.isEmpty else { return nil }

        var targetIndex = max(0, min(lineIndex, stripped.count - 1))
        while targetIndex < stripped.count && stripped[targetIndex].trimmingCharacters(in: .whitespaces).isEmpty {
            targetIndex += 1
        }
        guard targetIndex < stripped.count else { return nil }

        let targetLine = stripped[targetIndex]
        let indentation = String(targetLine.prefix(while: { $0 == " " || $0 == "\t" }))

        // Collect multi-line signature up to `{` or end of declaration header
        var signature = ""
        var scan = targetIndex
        var parenDepth = 0
        var seenOpenParen = false
        while scan < stripped.count && scan < targetIndex + 12 {
            let chunk = stripped[scan].trimmingCharacters(in: .whitespaces)
            if !signature.isEmpty { signature += " " }
            signature += chunk
            for ch in chunk {
                if ch == "(" { parenDepth += 1; seenOpenParen = true }
                else if ch == ")" { parenDepth = max(0, parenDepth - 1) }
            }
            if chunk.contains("{") || (!seenOpenParen && scan == targetIndex && !chunk.contains("func ") && !chunk.contains("init(")) {
                break
            }
            if seenOpenParen && parenDepth == 0 && (chunk.contains("{") || !chunk.hasSuffix(",")) {
                break
            }
            scan += 1
        }

        let commentLines = buildCommentLines(for: signature, indentation: indentation, settings: settings)
        var updated = stripped
        updated.insert(contentsOf: commentLines, at: targetIndex)
        return (updated.map { $0 + "\n" }, targetIndex)
    }

    static func buildCommentLines(
        for signature: String,
        indentation: String,
        settings: ExtensionSettings = ExtensionSettings()
    ) -> [String] {
        var result = ["\(indentation)/// <#Summary#>"]

        let isFunction = signature.contains("func ") || signature.contains("init(") || signature.contains("init?")
        guard isFunction else {
            return result
        }

        let parsed = parseFunctionSignature(signature)
        let includeThrows = settings.isProUnlocked && settings.includeThrowsInDocComments && parsed.canThrow

        if !parsed.params.isEmpty || parsed.hasReturn || includeThrows {
            result.append("\(indentation)///")
        }

        if parsed.params.count == 1 {
            result.append("\(indentation)/// - Parameter \(parsed.params[0]): <#Description#>")
        } else if parsed.params.count > 1 {
            result.append("\(indentation)/// - Parameters:")
            for param in parsed.params {
                result.append("\(indentation)///   - \(param): <#Description#>")
            }
        }

        if includeThrows {
            result.append("\(indentation)/// - Throws: <#Description#>")
        }

        if parsed.hasReturn {
            result.append("\(indentation)/// - Returns: <#Description#>")
        }

        return result
    }

    static func parseFunctionSignature(_ signature: String) -> (params: [String], hasReturn: Bool, canThrow: Bool) {
        guard let openIdx = signature.firstIndex(of: "(") else {
            return ([], false, false)
        }

        var depth = 0
        var closeIdx: String.Index?
        var idx = openIdx
        while idx < signature.endIndex {
            let ch = signature[idx]
            if ch == "(" { depth += 1 }
            else if ch == ")" {
                depth -= 1
                if depth == 0 {
                    closeIdx = idx
                    break
                }
            }
            idx = signature.index(after: idx)
        }

        guard let endParen = closeIdx else {
            return ([], false, false)
        }

        let paramString = String(signature[signature.index(after: openIdx)..<endParen])
            .trimmingCharacters(in: .whitespaces)
        let params = splitTopLevelCommas(paramString).compactMap(extractParamName)

        let trailing = String(signature[signature.index(after: endParen)..<signature.endIndex])
        let hasReturn = detectReturnType(in: trailing)
        let canThrow = detectThrows(in: trailing)

        return (params, hasReturn, canThrow)
    }

    private static func splitTopLevelCommas(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        var parts: [String] = []
        var current = ""
        var paren = 0
        var angle = 0
        var bracket = 0

        for ch in text {
            switch ch {
            case "(": paren += 1
            case ")": paren = max(0, paren - 1)
            case "<": angle += 1
            case ">": angle = max(0, angle - 1)
            case "[": bracket += 1
            case "]": bracket = max(0, bracket - 1)
            case "," where paren == 0 && angle == 0 && bracket == 0:
                parts.append(current)
                current = ""
                continue
            default:
                break
            }
            current.append(ch)
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            parts.append(current)
        }
        return parts
    }

    private static func extractParamName(from rawParam: String) -> String? {
        let beforeColon = rawParam.split(separator: ":", maxSplits: 1).first ?? Substring(rawParam)
        let tokens = beforeColon.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard let last = tokens.last, last != "_" else {
            return tokens.first.flatMap { $0 == "_" ? nil : $0 }
        }
        return last
    }

    private static func detectReturnType(in trailing: String) -> Bool {
        guard let arrowRange = trailing.range(of: "->") else {
            return false
        }
        var returnPart = String(trailing[arrowRange.upperBound...])
        if let braceIdx = returnPart.firstIndex(of: "{") {
            returnPart = String(returnPart[..<braceIdx])
        }
        if let whereIdx = returnPart.range(of: " where ") {
            returnPart = String(returnPart[..<whereIdx.lowerBound])
        }
        let cleaned = returnPart.trimmingCharacters(in: .whitespacesAndNewlines)
        return !cleaned.isEmpty && cleaned != "Void" && cleaned != "()"
    }

    private static func detectThrows(in trailing: String) -> Bool {
        var header = trailing
        if let arrowIdx = header.range(of: "->") {
            header = String(header[..<arrowIdx.lowerBound])
        } else if let braceIdx = header.firstIndex(of: "{") {
            header = String(header[..<braceIdx])
        }
        let tokens = header.split(whereSeparator: { $0.isWhitespace || $0 == "(" }).map(String.init)
        return tokens.contains("throws") || tokens.contains("rethrows")
    }
}
