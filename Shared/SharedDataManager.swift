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
            // Migration failed - delete old store and recreate
            try? FileManager.default.removeItem(at: storeURL)
            // Also remove WAL/SHM files
            let walURL = storeURL.appendingPathExtension("wal")
            let shmURL = storeURL.appendingPathExtension("shm")
            try? FileManager.default.removeItem(at: walURL)
            try? FileManager.default.removeItem(at: shmURL)

            do {
                modelContainer = try ModelContainer(
                    for: schema,
                    configurations: modelConfiguration
                )
            } catch {
                fatalError("Failed to create ModelContainer after reset: \(error)")
            }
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
