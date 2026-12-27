import Foundation

/// Sorts and deduplicates Swift `import` statements at the top of a source file.
public enum ImportSorter {
    private static let appleFrameworks: Set<String> = [
        "AppKit", "AVFoundation", "Combine", "CoreData", "CoreGraphics",
        "CoreLocation", "Foundation", "MapKit", "Metal", "Observation",
        "OSLog", "Security", "StoreKit", "SwiftData", "SwiftUI",
        "Testing", "UIKit", "WebKit", "XcodeKit", "XCTest"
    ]

    /// Returns updated lines with sorted imports, or `nil` if no changes are needed.
    public static func sortImports(
        in lines: [String],
        settings: ExtensionSettings = ExtensionSettings()
    ) -> [String]? {
        let stripped = lines.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }

        var index = 0
        var inBlockComment = false
        while index < stripped.count {
            let trimmed = stripped[index].trimmingCharacters(in: .whitespaces)
            if inBlockComment {
                if trimmed.contains("*/") { inBlockComment = false }
                index += 1
                continue
            }
            if trimmed.isEmpty || trimmed.hasPrefix("//") {
                index += 1
                continue
            }
            if trimmed.hasPrefix("/*") {
                if !trimmed.contains("*/") { inBlockComment = true }
                index += 1
                continue
            }
            break
        }

        guard index < stripped.count, isImportLine(stripped[index]) else {
            return nil
        }

        let firstImportIndex = index
        var lastImportIndex = index
        var regularImports: [String] = []
        var testableImports: [String] = []
        var seen = Set<String>()

        while index < stripped.count {
            let raw = stripped[index]
            let trimmed = raw.trimmingCharacters(in: .whitespaces)

            if isImportLine(trimmed) {
                lastImportIndex = index
                if seen.insert(trimmed).inserted {
                    if trimmed.hasPrefix("@testable ") {
                        testableImports.append(trimmed)
                    } else {
                        regularImports.append(trimmed)
                    }
                }
                index += 1
            } else if trimmed.isEmpty {
                index += 1
            } else {
                break
            }
        }

        let replacement: [String]
        if settings.isProUnlocked && settings.groupAppleImportsFirst {
            let apple = regularImports
                .filter { isAppleImport($0) }
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            let thirdParty = regularImports
                .filter { !isAppleImport($0) }
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            let testable = testableImports
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

            let groups = [apple, thirdParty, testable].filter { !$0.isEmpty }
            replacement = groups.enumerated().flatMap { offset, group in
                offset == 0 ? group : [""] + group
            }
        } else {
            regularImports.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            testableImports.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

            var combined: [String] = []
            combined.append(contentsOf: regularImports)
            if !regularImports.isEmpty && !testableImports.isEmpty {
                combined.append("")
            }
            combined.append(contentsOf: testableImports)
            replacement = combined
        }

        let existingSlice = Array(stripped[firstImportIndex...lastImportIndex])
        guard existingSlice != replacement else {
            return nil
        }

        var result = stripped
        result.replaceSubrange(firstImportIndex...lastImportIndex, with: replacement)
        return result.map { $0 + "\n" }
    }

    private static func isImportLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("import ") { return true }
        if trimmed.hasPrefix("@"), trimmed.contains(" import ") { return true }
        return false
    }

    private static func isAppleImport(_ line: String) -> Bool {
        guard let range = line.range(of: "import ") else { return false }
        let modulePart = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
        let rootModule = modulePart.split(separator: ".").first.map(String.init) ?? modulePart
        return appleFrameworks.contains(rootModule)
    }
}
