import Foundation

/// Converts selected JSON objects or `key: value` / `key = value` lines into a `Codable` Swift `struct`.
public enum JsonToSwiftStructConverter {
    public struct Property: Equatable {
        public let originalKey: String
        public let swiftName: String
        public let swiftType: String
    }

    struct StructModel {
        let name: String
        let properties: [Property]
        let nestedStructs: [StructModel]
    }

    /// Converts the selected lines in `lines` (`startLine...endLine`) into a Swift `struct`.
    /// Returns `nil` if the selection cannot be parsed as JSON or key-value pairs.
    public static func convertSelection(
        in lines: [String],
        startLine: Int,
        endLine: Int,
        structName: String = "<#ModelName#>",
        settings: ExtensionSettings = ExtensionSettings()
    ) -> [String]? {
        let stripped = lines.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
        guard !stripped.isEmpty else { return nil }

        let safeStart = max(0, min(startLine, stripped.count - 1))
        let safeEnd = max(safeStart, min(endLine, stripped.count - 1))

        let selectedLines = Array(stripped[safeStart...safeEnd])
        let indentation = String(selectedLines.first?.prefix(while: { $0 == " " || $0 == "\t" }) ?? "")
        let joined = selectedLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !joined.isEmpty else { return nil }

        let allowNested = settings.isProUnlocked && settings.generateNestedStructs
        let model: StructModel
        if let jsonModel = parseJSONObject(joined, name: structName, allowNested: allowNested) {
            model = jsonModel
        } else if let kvProps = parseKeyValueLines(selectedLines) {
            model = StructModel(name: structName, properties: kvProps, nestedStructs: [])
        } else {
            return nil
        }

        guard !model.properties.isEmpty else { return nil }

        let structLines = renderStruct(model, settings: settings, indentation: indentation)
        var result = stripped
        result.replaceSubrange(safeStart...safeEnd, with: structLines)
        return result.map { $0 + "\n" }
    }

    static func parseJSONObject(_ text: String, name: String, allowNested: Bool) -> StructModel? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return buildStructModel(from: object, name: name, allowNested: allowNested)
    }

    private static func buildStructModel(from object: [String: Any], name: String, allowNested: Bool) -> StructModel {
        var properties: [Property] = []
        var nestedStructs: [StructModel] = []

        for key in object.keys.sorted() {
            let value = object[key]!
            let swiftName = toCamelCase(key)

            if allowNested, let dict = value as? [String: Any] {
                let nestedName = toPascalCase(key)
                nestedStructs.append(buildStructModel(from: dict, name: nestedName, allowNested: true))
                properties.append(Property(originalKey: key, swiftName: swiftName, swiftType: nestedName))
            } else if allowNested, let array = value as? [[String: Any]], let first = array.first {
                let itemName = singularize(toPascalCase(key))
                nestedStructs.append(buildStructModel(from: first, name: itemName, allowNested: true))
                properties.append(Property(originalKey: key, swiftName: swiftName, swiftType: "[\(itemName)]"))
            } else {
                properties.append(Property(
                    originalKey: key,
                    swiftName: swiftName,
                    swiftType: inferSwiftType(fromJSONValue: value)
                ))
            }
        }

        return StructModel(name: name, properties: properties, nestedStructs: nestedStructs)
    }

    static func parseKeyValueLines(_ lines: [String]) -> [Property]? {
        var props: [Property] = []
        for raw in lines {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            let separator: Character
            if trimmed.contains(":") {
                separator = ":"
            } else if trimmed.contains("=") {
                separator = "="
            } else {
                return nil
            }

            let parts = trimmed.split(separator: separator, maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard parts.count == 2 else { return nil }

            let rawKey = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            let rawValue = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: ",;"))
            guard !rawKey.isEmpty, !rawValue.isEmpty else { return nil }

            props.append(Property(
                originalKey: rawKey,
                swiftName: toCamelCase(rawKey),
                swiftType: inferSwiftType(fromValueString: rawValue)
            ))
        }
        return props.isEmpty ? nil : props
    }

    static func renderStruct(
        _ model: StructModel,
        settings: ExtensionSettings,
        indentation: String
    ) -> [String] {
        let keyword = settings.effectiveUseVarProperties ? "var" : "let"
        var lines: [String] = []
        lines.append("\(indentation)struct \(model.name): \(settings.effectiveConformance.rawValue) {")

        for prop in model.properties {
            lines.append("\(indentation)    \(keyword) \(prop.swiftName): \(prop.swiftType)")
        }

        if settings.generateCodingKeys, model.properties.contains(where: { $0.originalKey != $0.swiftName }) {
            lines.append("")
            lines.append("\(indentation)    enum CodingKeys: String, CodingKey {")
            for prop in model.properties {
                if prop.originalKey == prop.swiftName {
                    lines.append("\(indentation)        case \(prop.swiftName)")
                } else {
                    lines.append("\(indentation)        case \(prop.swiftName) = \"\(prop.originalKey)\"")
                }
            }
            lines.append("\(indentation)    }")
        }

        for nested in model.nestedStructs {
            lines.append("")
            lines.append(contentsOf: renderStruct(nested, settings: settings, indentation: indentation + "    "))
        }

        lines.append("\(indentation)}")
        return lines
    }

    static func toCamelCase(_ key: String) -> String {
        let parts = key
            .split(whereSeparator: { $0 == "_" || $0 == "-" || $0 == " " })
            .map(String.init)
            .filter { !$0.isEmpty }

        guard let first = parts.first else { return key }
        let head = first.prefix(1).lowercased() + first.dropFirst()
        let tail = parts.dropFirst().map { part in
            part.prefix(1).uppercased() + part.dropFirst()
        }
        return ([head] + tail).joined()
    }

    static func toPascalCase(_ key: String) -> String {
        let camel = toCamelCase(key)
        guard !camel.isEmpty else { return "NestedModel" }
        return camel.prefix(1).uppercased() + camel.dropFirst()
    }

    private static func singularize(_ name: String) -> String {
        if name.count > 3 && name.hasSuffix("ies") {
            return String(name.dropLast(3)) + "y"
        }
        if name.count > 2 && name.hasSuffix("s") && !name.hasSuffix("ss") {
            return String(name.dropLast())
        }
        return name
    }

    private static func inferSwiftType(fromJSONValue value: Any) -> String {
        switch value {
        case is NSNull:
            return "String?"
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return "Bool"
            }
            let doubleVal = number.doubleValue
            if floor(doubleVal) == doubleVal && !String(describing: number).contains(".") {
                return "Int"
            }
            return "Double"
        case is String:
            return "String"
        case let array as [Any]:
            if let first = array.first {
                return "[\(inferSwiftType(fromJSONValue: first))]"
            }
            return "[String]"
        case is [String: Any]:
            return "[String: Any]"
        default:
            return "String"
        }
    }

    private static func inferSwiftType(fromValueString value: String) -> String {
        let knownTypes: Set<String> = [
            "String", "Int", "Double", "Float", "Bool", "Date", "URL", "UUID", "Data"
        ]
        if knownTypes.contains(value) || value.hasPrefix("[") && value.hasSuffix("]") || value.hasSuffix("?") {
            return value
        }
        if value == "true" || value == "false" {
            return "Bool"
        }
        if Int(value) != nil {
            return "Int"
        }
        if Double(value) != nil {
            return "Double"
        }
        return "String"
    }
}
