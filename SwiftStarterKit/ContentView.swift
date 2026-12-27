import StoreKit
import SwiftUI

struct ContentView: View {
    @State private var settings = ExtensionSettings.load()
    @State private var store = ProStoreManager()

    private let commands: [(title: String, detail: String, symbol: String)] = [
        ("Sort Imports", "Alphabetizes and deduplicates import statements.", "arrow.up.arrow.down"),
        ("Generate Doc Comment", "Inserts a /// Swift doc template for declarations.", "text.bubble"),
        ("Insert MARK Section", "Inserts a formatted // MARK: - section header.", "bookmark"),
        ("JSON / Key-Value to Swift Struct", "Converts JSON or key: value lines into a Swift struct.", "curlybraces"),
        ("Generate Memberwise Init", "Generates an init(...) from selected stored properties.", "wand.and.stars")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerView
                Divider()
                commandsSection
                Divider()
                proFeaturesSection
                Divider()
                setupSection
            }
            .padding(24)
        }
        .task {
            await store.loadProduct()
            if await store.hasActiveProEntitlement() {
                settings.isProUnlocked = true
            }
            await store.observeTransactions {
                settings.isProUnlocked = true
            }
        }
        .onChange(of: settings) { _, newValue in
            newValue.save()
        }
    }

    private var headerView: some View {
        HStack(spacing: 12) {
            Image(systemName: "hammer.circle.fill")
                .font(.system(size: 36))
                .foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("SwiftStarterKit")
                        .font(.title.bold())
                    Text(settings.isProUnlocked ? "PRO" : "FREE")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            (settings.isProUnlocked ? Color.blue : Color.secondary).opacity(0.15),
                            in: Capsule()
                        )
                        .foregroundStyle(settings.isProUnlocked ? .blue : .secondary)
                }
                Text("Xcode Source Editor Extension")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var commandsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Included Commands (Free)")
                .font(.headline)

            ForEach(commands, id: \.title) { item in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: item.symbol)
                        .frame(width: 22)
                        .foregroundStyle(.blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.body.weight(.semibold))
                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var proFeaturesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Pro Features")
                    .font(.headline)
                Spacer()
                if !settings.isProUnlocked {
                    Button(store.product.map { "Upgrade (\($0.displayPrice))" } ?? "Upgrade to Pro") {
                        Task {
                            if await store.purchasePro() {
                                settings.isProUnlocked = true
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(store.isPurchasing)

                    Button("Restore") {
                        Task {
                            if await store.restorePurchases() {
                                settings.isProUnlocked = true
                            }
                        }
                    }
                    .controlSize(.small)
                }
            }

            if let statusMessage = store.statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Toggle("1. Nested JSON Structs (objects & arrays)", isOn: $settings.generateNestedStructs)
                Toggle("2. Apple-First Import Grouping", isOn: $settings.groupAppleImportsFirst)
                Toggle("3. Rich Doc Comments (- Throws:)", isOn: $settings.includeThrowsInDocComments)
                Toggle("4. Use `var` instead of `let` in structs", isOn: $settings.useVarProperties)

                Picker("Struct Conformance", selection: $settings.conformance) {
                    ForEach(ExtensionSettings.StructConformance.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }
            .disabled(!settings.isProUnlocked)

            Toggle("Generate CodingKeys for snake_case (Free & Pro)", isOn: $settings.generateCodingKeys)

            #if DEBUG
            Toggle("Preview Pro Mode (Debug Only)", isOn: $settings.isProUnlocked)
                .toggleStyle(.switch)
                .controlSize(.small)
                .foregroundStyle(.secondary)
            #endif
        }
    }

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("How to Enable in Xcode")
                .font(.headline)
            Text("1. Open System Settings → General → Login Items & Extensions → Xcode Source Editor.")
            Text("2. Enable SwiftStarterKit, then restart Xcode and check Editor → SwiftStarterKit.")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
