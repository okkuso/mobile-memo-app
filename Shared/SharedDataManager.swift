import Foundation
import SwiftData

@MainActor
final class SharedDataManager {
    static let shared = SharedDataManager()

    let modelContainer: ModelContainer

    private init() {
        let schema = Schema([Memo.self, WidgetSettings.self])

        let storeURL: URL
        if let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppConstants.appGroupIdentifier
        ) {
            storeURL = containerURL.appendingPathComponent("MemoApp.store")
        } else {
            // Fallback for previews / testing
            storeURL = URL.applicationSupportDirectory.appendingPathComponent("MemoApp.store")
        }

        let modelConfiguration = ModelConfiguration(
            schema: schema,
            url: storeURL
        )

        do {
            modelContainer = try ModelContainer(
                for: schema,
                configurations: modelConfiguration
            )
        } catch {
            // The store could not be opened (most likely a failed schema migration).
            // Never delete user data here: move the store aside so it can be recovered,
            // then start with an empty store so the app still launches.
            print("SharedDataManager: failed to open store, moving it aside: \(error)")
            Self.moveStoreAside(at: storeURL)

            do {
                modelContainer = try ModelContainer(
                    for: schema,
                    configurations: modelConfiguration
                )
            } catch {
                fatalError("Failed to create ModelContainer after moving store aside: \(error)")
            }
        }
    }

    /// Renames the store and its WAL/SHM sidecar files to `<name>.broken-<timestamp>.*`
    /// so a store that fails to open is preserved instead of destroyed.
    private static func moveStoreAside(at storeURL: URL) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let suffix = "broken-\(formatter.string(from: Date()))"

        let fileManager = FileManager.default
        for sidecar in ["", "wal", "shm"] {
            let source = sidecar.isEmpty ? storeURL : storeURL.appendingPathExtension(sidecar)
            guard fileManager.fileExists(atPath: source.path) else { continue }
            let destination = sidecar.isEmpty
                ? storeURL.appendingPathExtension(suffix)
                : storeURL.appendingPathExtension(suffix).appendingPathExtension(sidecar)
            try? fileManager.moveItem(at: source, to: destination)
        }
    }

    // MARK: - Memo Operations

    func fetchMemos() -> [Memo] {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<Memo>(
            sortBy: [SortDescriptor(\Memo.updatedAt, order: .reverse)]
        )
        let memos = (try? context.fetch(descriptor)) ?? []
        return memos.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.updatedAt > b.updatedAt
        }
    }

    func fetchMemo(by id: UUID) -> Memo? {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<Memo>(
            predicate: #Predicate<Memo> { $0.id == id }
        )
        return try? context.fetch(descriptor).first
    }

    func createMemo(title: String = "", content: String = "", colorHex: String = "#FDFD96") -> Memo {
        let memo = Memo(title: title, content: content, colorHex: colorHex)
        modelContainer.mainContext.insert(memo)
        try? modelContainer.mainContext.save()
        return memo
    }

    func deleteMemo(_ memo: Memo) {
        modelContainer.mainContext.delete(memo)
        try? modelContainer.mainContext.save()
    }

    // MARK: - Widget Settings Operations

    func fetchWidgetSettings() -> WidgetSettings {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<WidgetSettings>()
        if let settings = try? context.fetch(descriptor).first {
            return settings
        }
        // Create default settings if none exist
        let settings = WidgetSettings()
        context.insert(settings)
        try? context.save()
        return settings
    }

    func saveContext() {
        try? modelContainer.mainContext.save()
    }
}
