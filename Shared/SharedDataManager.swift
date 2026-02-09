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
                configurations: [modelConfiguration]
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    // MARK: - Memo Operations

    func fetchMemos(sortBy sortDescriptor: SortDescriptor<Memo> = SortDescriptor(\Memo.updatedAt, order: .reverse)) -> [Memo] {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<Memo>(sortBy: [
            SortDescriptor(\Memo.isPinned, order: .reverse),
            sortDescriptor,
        ])
        return (try? context.fetch(descriptor)) ?? []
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
