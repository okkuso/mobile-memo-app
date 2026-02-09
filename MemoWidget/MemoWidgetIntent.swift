import AppIntents
import SwiftData
import WidgetKit

struct MemoEntity: AppEntity {
    var id: UUID
    var title: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "メモ")
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    static var defaultQuery = MemoEntityQuery()
}

struct MemoEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [MemoEntity] {
        let memos = await fetchAllMemos()
        return memos.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [MemoEntity] {
        await fetchAllMemos()
    }

    func defaultResult() async -> MemoEntity? {
        await fetchAllMemos().first
    }

    @MainActor
    private func fetchAllMemos() -> [MemoEntity] {
        let manager = SharedDataManager.shared
        let memos = manager.fetchMemos()
        return memos.map { MemoEntity(id: $0.id, title: $0.title.isEmpty ? "無題のメモ" : $0.title) }
    }
}

struct SelectMemoIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "メモを選択"
    static var description: IntentDescription = IntentDescription("ウィジェットに表示するメモを選択します")

    @Parameter(title: "メモ")
    var memo: MemoEntity?
}
