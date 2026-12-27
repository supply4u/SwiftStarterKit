import Testing
@testable import SwiftStarterKitCore

@Suite("SwiftStarterKitCore Tests")
struct SwiftStarterKitTests {
    // MARK: - ImportSorter

    @Test("Sorts and deduplicates regular and @testable imports")
    func sortImportsBasic() {
        let input = [
            "// Header comment\n",
            "\n",
            "import UIKit\n",
            "@testable import MyApp\n",
            "import Foundation\n",
            "import UIKit\n",
            "import SwiftUI\n",
            "\n",
            "struct Foo {}\n"
        ]

        let output = ImportSorter.sortImports(in: input)
        #expect(output == [
            "// Header comment\n",
            "\n",
            "import Foundation\n",
            "import SwiftUI\n",
            "import UIKit\n",
            "\n",
            "@testable import MyApp\n",
            "\n",
            "struct Foo {}\n"
        ])
    }

    @Test("Returns nil when imports are already sorted")
    func sortImportsAlreadySorted() {
        let input = [
            "import Foundation\n",
            "import SwiftUI\n",
            "\n",
            "struct Bar {}\n"
        ]
        #expect(ImportSorter.sortImports(in: input) == nil)
    }

    // MARK: - DocCommentGenerator

    @Test("Generates doc comment for function with multiple parameters and return type")
    func docCommentMultiParamFunc() {
        let input = [
            "struct Service {\n",
            "    func fetchUser(id: String, includeProfile flag: Bool) async throws -> User {\n",
            "        fatalError()\n",
            "    }\n",
            "}\n"
        ]

        let result = DocCommentGenerator.insertDocComment(in: input, at: 1)
        #expect(result?.insertedLine == 1)
        #expect(result?.lines == [
            "struct Service {\n",
            "    /// <#Summary#>\n",
            "    ///\n",
            "    /// - Parameters:\n",
            "    ///   - id: <#Description#>\n",
            "    ///   - flag: <#Description#>\n",
            "    /// - Returns: <#Description#>\n",
            "    func fetchUser(id: String, includeProfile flag: Bool) async throws -> User {\n",
            "        fatalError()\n",
            "    }\n",
            "}\n"
        ])
    }

    @Test("Generates single-parameter doc comment without Returns for Void")
    func docCommentSingleParamVoid() {
        let input = [
            "func log(_ message: String) {\n",
            "    print(message)\n",
            "}\n"
        ]

        let result = DocCommentGenerator.insertDocComment(in: input, at: 0)
        #expect(result?.lines.prefix(3).map { $0 } == [
            "/// <#Summary#>\n",
            "///\n",
            "/// - Parameter message: <#Description#>\n"
        ])
    }

    // MARK: - MarkSectionInserter

    @Test("Converts selected text into MARK section header")
    func insertMarkFromSelection() {
        let input = [
            "struct View {\n",
            "    Properties\n",
            "    let name: String\n",
            "}\n"
        ]

        let result = MarkSectionInserter.insertMark(
            in: input,
            startLine: 1,
            startColumn: 4,
            endLine: 1,
            endColumn: 14
        )
        #expect(result.markLine == 1)
        #expect(result.lines[1] == "    // MARK: - Properties\n")
    }

    @Test("Inserts placeholder MARK header above non-empty line when no selection")
    func insertMarkPlaceholder() {
        let input = [
            "    let title: String\n"
        ]

        let result = MarkSectionInserter.insertMark(
            in: input,
            startLine: 0,
            startColumn: 0,
            endLine: 0,
            endColumn: 0
        )
        #expect(result.markLine == 0)
        #expect(result.lines == [
            "    // MARK: - <#Section Name#>\n",
            "    let title: String\n"
        ])
    }

    // MARK: - JsonToSwiftStructConverter

    @Test("Converts JSON object with snake_case keys into Codable struct with CodingKeys")
    func jsonToSwiftStruct() {
        let input = [
            "{\n",
            "  \"user_id\": 42,\n",
            "  \"display_name\": \"Ada\",\n",
            "  \"is_active\": true,\n",
            "  \"score\": 9.5\n",
            "}\n"
        ]

        let output = JsonToSwiftStructConverter.convertSelection(
            in: input,
            startLine: 0,
            endLine: 5,
            structName: "User"
        )

        #expect(output == [
            "struct User: Codable {\n",
            "    let displayName: String\n",
            "    let isActive: Bool\n",
            "    let score: Double\n",
            "    let userId: Int\n",
            "\n",
            "    enum CodingKeys: String, CodingKey {\n",
            "        case displayName = \"display_name\"\n",
            "        case isActive = \"is_active\"\n",
            "        case score\n",
            "        case userId = \"user_id\"\n",
            "    }\n",
            "}\n"
        ])
    }

    @Test("Converts key-value lines into Codable struct")
    func keyValueLinesToSwiftStruct() {
        let input = [
            "    title: String\n",
            "    count = 10\n"
        ]

        let output = JsonToSwiftStructConverter.convertSelection(
            in: input,
            startLine: 0,
            endLine: 1,
            structName: "Item"
        )

        #expect(output == [
            "    struct Item: Codable {\n",
            "        let title: String\n",
            "        let count: Int\n",
            "    }\n"
        ])
    }

    // MARK: - MemberwiseInitGenerator (Free)

    @Test("Generates memberwise init for public class with default values")
    func memberwiseInitPublicClass() {
        let input = [
            "public class UserService {\n",
            "    let apiKey: String\n",
            "    var timeout: Double = 30.0\n",
            "}\n"
        ]

        let output = MemberwiseInitGenerator.insertMemberwiseInit(in: input, startLine: 1, endLine: 2)
        #expect(output == [
            "public class UserService {\n",
            "    let apiKey: String\n",
            "    var timeout: Double = 30.0\n",
            "\n",
            "    public init(\n",
            "        apiKey: String,\n",
            "        timeout: Double = 30.0\n",
            "    ) {\n",
            "        self.apiKey = apiKey\n",
            "        self.timeout = timeout\n",
            "    }\n",
            "}\n"
        ])
    }

    // MARK: - Pro Features

    @Test("Pro: groups Apple frameworks before third-party imports")
    func proAppleFirstImportGrouping() {
        let input = [
            "import Alamofire\n",
            "import SwiftUI\n",
            "import Foundation\n",
            "@testable import MyApp\n"
        ]
        let pro = ExtensionSettings(isProUnlocked: true, groupAppleImportsFirst: true)
        let output = ImportSorter.sortImports(in: input, settings: pro)
        #expect(output == [
            "import Foundation\n",
            "import SwiftUI\n",
            "\n",
            "import Alamofire\n",
            "\n",
            "@testable import MyApp\n"
        ])
    }

    @Test("Pro: adds - Throws: to doc comment for throwing functions")
    func proDocCommentThrows() {
        let input = [
            "func load(id: Int) throws -> String {\n",
            "    \"\"\n",
            "}\n"
        ]
        let pro = ExtensionSettings(isProUnlocked: true, includeThrowsInDocComments: true)
        let result = DocCommentGenerator.insertDocComment(in: input, at: 0, settings: pro)
        #expect(result?.lines.prefix(5).map { $0 } == [
            "/// <#Summary#>\n",
            "///\n",
            "/// - Parameter id: <#Description#>\n",
            "/// - Throws: <#Description#>\n",
            "/// - Returns: <#Description#>\n"
        ])
    }

    @Test("Pro: generates nested JSON structs with custom var and Decodable")
    func proNestedJsonStructs() {
        let input = [
            "{\n",
            "  \"address\": { \"city\": \"NYC\" },\n",
            "  \"items\": [{ \"id\": 1 }]\n",
            "}\n"
        ]
        let pro = ExtensionSettings(
            isProUnlocked: true,
            generateNestedStructs: true,
            useVarProperties: true,
            conformance: .decodable
        )
        let output = JsonToSwiftStructConverter.convertSelection(
            in: input,
            startLine: 0,
            endLine: 3,
            structName: "Order",
            settings: pro
        )
        #expect(output == [
            "struct Order: Decodable {\n",
            "    var address: Address\n",
            "    var items: [Item]\n",
            "\n",
            "    struct Address: Decodable {\n",
            "        var city: String\n",
            "    }\n",
            "\n",
            "    struct Item: Decodable {\n",
            "        var id: Int\n",
            "    }\n",
            "}\n"
        ])
    }
}
