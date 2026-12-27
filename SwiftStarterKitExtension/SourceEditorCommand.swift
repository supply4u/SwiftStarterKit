import Foundation
import XcodeKit

final class SourceEditorCommand: NSObject, XCSourceEditorCommand {
    private enum CommandID {
        static let sortImports = "com.jarrod.SwiftStarterKit.SortImports"
        static let generateDocComment = "com.jarrod.SwiftStarterKit.GenerateDocComment"
        static let insertMarkSection = "com.jarrod.SwiftStarterKit.InsertMarkSection"
        static let jsonToSwiftStruct = "com.jarrod.SwiftStarterKit.JsonToSwiftStruct"
        static let generateMemberwiseInit = "com.jarrod.SwiftStarterKit.GenerateMemberwiseInit"
    }

    func perform(
        with invocation: XCSourceEditorCommandInvocation,
        completionHandler: @escaping (Error?) -> Void
    ) {
        let buffer = invocation.buffer
        guard let lines = buffer.lines as? [String] else {
            completionHandler(nil)
            return
        }

        let selection = buffer.selections.firstObject as? XCSourceTextRange
        let startLine = selection?.start.line ?? 0
        let startColumn = selection?.start.column ?? 0
        let endLine = selection?.end.line ?? startLine
        let endColumn = selection?.end.column ?? startColumn
        let settings = ExtensionSettings.load()

        switch invocation.commandIdentifier {
        case CommandID.sortImports:
            if let updated = ImportSorter.sortImports(in: lines, settings: settings) {
                replaceAllLines(in: buffer, with: updated)
            }

        case CommandID.generateDocComment:
            if let result = DocCommentGenerator.insertDocComment(in: lines, at: startLine, settings: settings) {
                replaceAllLines(in: buffer, with: result.lines)
                let newCursor = XCSourceTextPosition(line: result.insertedLine, column: 4)
                buffer.selections.setArray([XCSourceTextRange(start: newCursor, end: newCursor)])
            }

        case CommandID.insertMarkSection:
            let result = MarkSectionInserter.insertMark(
                in: lines,
                startLine: startLine,
                startColumn: startColumn,
                endLine: endLine,
                endColumn: endColumn
            )
            replaceAllLines(in: buffer, with: result.lines)
            let newCursor = XCSourceTextPosition(line: result.markLine, column: 0)
            buffer.selections.setArray([XCSourceTextRange(start: newCursor, end: newCursor)])

        case CommandID.jsonToSwiftStruct:
            if let updated = JsonToSwiftStructConverter.convertSelection(
                in: lines,
                startLine: startLine,
                endLine: endLine,
                settings: settings
            ) {
                replaceAllLines(in: buffer, with: updated)
            } else {
                let error = NSError(
                    domain: "com.jarrod.SwiftStarterKit",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Select a valid JSON object or key: value lines to convert into a Swift struct."
                    ]
                )
                completionHandler(error)
                return
            }

        case CommandID.generateMemberwiseInit:
            if let updated = MemberwiseInitGenerator.insertMemberwiseInit(
                in: lines,
                startLine: startLine,
                endLine: endLine
            ) {
                replaceAllLines(in: buffer, with: updated)
            } else {
                let error = NSError(
                    domain: "com.jarrod.SwiftStarterKit",
                    code: 2,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Select one or more typed `let`/`var` property lines to generate an initializer."
                    ]
                )
                completionHandler(error)
                return
            }

        default:
            break
        }

        completionHandler(nil)
    }

    private func replaceAllLines(in buffer: XCSourceTextBuffer, with newLines: [String]) {
        buffer.lines.removeAllObjects()
        buffer.lines.addObjects(from: newLines)
    }
}
