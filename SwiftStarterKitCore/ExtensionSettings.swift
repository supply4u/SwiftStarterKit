import Foundation

/// Shared configuration between the SwiftStarterKit host app and Xcode extension.
public struct ExtensionSettings: Codable, Equatable, Sendable {
    public enum StructConformance: String, CaseIterable, Codable, Sendable {
        case codable = "Codable"
        case decodable = "Decodable"
        case codableSendable = "Codable, Sendable"
    }

    // MARK: - Pro Gate
    public var isProUnlocked: Bool

    // MARK: - Pro Feature 1 & 2: JSON -> Swift Struct Options
    public var generateNestedStructs: Bool
    public var useVarProperties: Bool
    public var conformance: StructConformance
    public var generateCodingKeys: Bool

    // MARK: - Pro Feature 3: Apple-First Import Grouping
    public var groupAppleImportsFirst: Bool

    // MARK: - Pro Feature 4: Rich Doc Comments (- Throws:)
    public var includeThrowsInDocComments: Bool

    public init(
        isProUnlocked: Bool = false,
        generateNestedStructs: Bool = true,
        useVarProperties: Bool = false,
        conformance: StructConformance = .codable,
        generateCodingKeys: Bool = true,
        groupAppleImportsFirst: Bool = true,
        includeThrowsInDocComments: Bool = true
    ) {
        self.isProUnlocked = isProUnlocked
        self.generateNestedStructs = generateNestedStructs
        self.useVarProperties = useVarProperties
        self.conformance = conformance
        self.generateCodingKeys = generateCodingKeys
        self.groupAppleImportsFirst = groupAppleImportsFirst
        self.includeThrowsInDocComments = includeThrowsInDocComments
    }

    /// Effective conformance (Free tier always uses `Codable`).
    public var effectiveConformance: StructConformance {
        isProUnlocked ? conformance : .codable
    }

    /// Effective `var` toggle (Free tier always uses `let`).
    public var effectiveUseVarProperties: Bool {
        isProUnlocked ? useVarProperties : false
    }

    public static let appGroupID = "group.com.jarrod.SwiftStarterKit"
    private static let storageKey = "SwiftStarterKit.ExtensionSettings"

    public static func load(from defaults: UserDefaults? = UserDefaults(suiteName: appGroupID)) -> ExtensionSettings {
        guard let defaults,
              let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(ExtensionSettings.self, from: data) else {
            return ExtensionSettings()
        }
        return decoded
    }

    public func save(to defaults: UserDefaults? = UserDefaults(suiteName: appGroupID)) {
        guard let defaults,
              let data = try? JSONEncoder().encode(self) else {
            return
        }
        defaults.set(data, forKey: Self.storageKey)
    }
}
