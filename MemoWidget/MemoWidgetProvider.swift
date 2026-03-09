import WidgetKit
import SwiftData
import SwiftUI

struct MemoEntryData: Sendable {
    let id: UUID
    let title: String
    let content: String
    let colorHex: String
    let isPinned: Bool
    let updatedAt: Date

    static let sample = MemoEntryData(
        id: UUID(),
        title: "サンプルメモ",
        content: "これはサンプルのメモです。ウィジェットに表示されるプレビューテキストです。",
        colorHex: "#FDFD96",
        isPinned: false,
        updatedAt: Date()
    )

    static let sampleList: [MemoEntryData] = [
        MemoEntryData(id: UUID(), title: "買い物リスト", content: "牛乳、卵、パン", colorHex: "#FDFD96", isPinned: true, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "タスク", content: "レポートを提出する", colorHex: "#BAE1FF", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "アイデア", content: "新しいプロジェクトの企画", colorHex: "#BAFFC9", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "メモ4", content: "会議のメモ", colorHex: "#FFB3BA", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "メモ5", content: "読書リスト", colorHex: "#E8BAFF", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "メモ6", content: "レシピメモ", colorHex: "#FFE4BA", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "メモ7", content: "旅行の計画", colorHex: "#FFFFFF", isPinned: false, updatedAt: Date()),
        MemoEntryData(id: UUID(), title: "メモ8", content: "日記", colorHex: "#FDFD96", isPinned: false, updatedAt: Date()),
    ]
}

struct WidgetSettingsData: Sendable {
    let fontSize: Double
    let fontName: String
    let backgroundColorHex: String
    let textColorHex: String
    let opacity: Double
    let displayMode: String
    let selectedMemoId: UUID?
    let showTitle: Bool

    static let defaults = WidgetSettingsData(
        fontSize: 14.0,
        fontName: "default",
        backgroundColorHex: "#FDFD96",
        textColorHex: "#333333",
        opacity: 1.0,
        displayMode: DisplayMode.single.rawValue,
        selectedMemoId: nil,
        showTitle: true
    )
}

struct MemoWidgetEntry: TimelineEntry {
    let date: Date
    let memos: [MemoEntryData]
    let settings: WidgetSettingsData
    let selectedMemo: MemoEntryData?
}

struct MemoWidgetProvider: AppIntentTimelineProvider {
    typealias Entry = MemoWidgetEntry
    typealias Intent = SelectMemoIntent

    func placeholder(in context: Context) -> MemoWidgetEntry {
        MemoWidgetEntry(
            date: Date(),
            memos: MemoEntryData.sampleList,
            settings: .defaults,
            selectedMemo: MemoEntryData.sample
        )
    }

    func snapshot(for configuration: SelectMemoIntent, in context: Context) async -> MemoWidgetEntry {
        MemoWidgetEntry(
            date: Date(),
            memos: MemoEntryData.sampleList,
            settings: .defaults,
            selectedMemo: MemoEntryData.sample
        )
    }

    func timeline(for configuration: SelectMemoIntent, in context: Context) async -> Timeline<MemoWidgetEntry> {
        let entry = await loadEntry(for: configuration)
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date()
        return Timeline(entries: [entry], policy: .after(nextUpdate))
    }

    @MainActor
    private func loadEntry(for configuration: SelectMemoIntent) -> MemoWidgetEntry {
        let manager = SharedDataManager.shared
        let memos = manager.fetchMemos()
        let widgetSettings = manager.fetchWidgetSettings()

        let memoDataList = memos.map { memo in
            MemoEntryData(
                id: memo.id,
                title: memo.title.isEmpty ? "無題のメモ" : memo.title,
                content: memo.content,
                colorHex: memo.colorHex,
                isPinned: memo.isPinned,
                updatedAt: memo.updatedAt
            )
        }

        let settingsData = WidgetSettingsData(
            fontSize: widgetSettings.fontSize,
            fontName: widgetSettings.fontName,
            backgroundColorHex: widgetSettings.backgroundColorHex,
            textColorHex: widgetSettings.textColorHex,
            opacity: widgetSettings.opacity,
            displayMode: widgetSettings.displayMode,
            selectedMemoId: widgetSettings.selectedMemoId,
            showTitle: widgetSettings.showTitle
        )

        // Determine selected memo: intent selection takes priority, then settings, then first memo
        let selectedMemoId = configuration.memo?.id ?? settingsData.selectedMemoId
        let selectedMemo: MemoEntryData?
        if let selectedId = selectedMemoId {
            selectedMemo = memoDataList.first { $0.id == selectedId }
        } else {
            selectedMemo = memoDataList.first
        }

        return MemoWidgetEntry(
            date: Date(),
            memos: memoDataList,
            settings: settingsData,
            selectedMemo: selectedMemo
        )
    }
}
