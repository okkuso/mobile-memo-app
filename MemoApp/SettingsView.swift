import SwiftUI
import SwiftData
import WidgetKit

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allSettings: [WidgetSettings]
    @Query(sort: \Memo.updatedAt, order: .reverse) private var memos: [Memo]

    @State private var fontSize: Double = 14.0
    @State private var fontName: String = "default"
    @State private var backgroundColor: Color = Color(hex: "#FDFD96")
    @State private var textColor: Color = Color(hex: "#333333")
    @State private var displayMode: DisplayMode = .single
    @State private var selectedMemoId: UUID?
    @State private var showTitle: Bool = true
    @State private var hasLoaded: Bool = false

    private let fontOptions: [(name: String, label: String)] = [
        ("default", "デフォルト"),
        ("Hiragino Sans", "ヒラギノ角ゴ"),
        ("Hiragino Mincho ProN", "ヒラギノ明朝"),
        ("Courier", "Courier"),
        ("Menlo", "Menlo"),
    ]

    private var settings: WidgetSettings {
        if let existing = allSettings.first {
            return existing
        }
        let newSettings = WidgetSettings()
        modelContext.insert(newSettings)
        try? modelContext.save()
        return newSettings
    }

    var body: some View {
        NavigationStack {
            Form {
                displaySettingsSection
                colorSettingsSection

                if displayMode == .single {
                    memoSelectionSection
                }

                previewSection
                BackupSection()
            }
            .navigationTitle("ウィジェット設定")
            .onAppear {
                if !hasLoaded {
                    loadSettings()
                    hasLoaded = true
                }
            }
        }
    }

    // MARK: - Display Settings

    private var displaySettingsSection: some View {
        Section("表示設定") {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("フォントサイズ")
                    Spacer()
                    Text("\(Int(fontSize))pt")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $fontSize, in: 8...32, step: 1)
                    .onChange(of: fontSize) { _, _ in applySettings() }
            }

            Picker("フォント", selection: $fontName) {
                ForEach(fontOptions, id: \.name) { option in
                    Text(option.label).tag(option.name)
                }
            }
            .onChange(of: fontName) { _, _ in applySettings() }

            Picker("表示モード", selection: $displayMode) {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: displayMode) { _, _ in applySettings() }

            Toggle("タイトルを表示", isOn: $showTitle)
                .onChange(of: showTitle) { _, _ in applySettings() }
        }
    }

    // MARK: - Color Settings

    private var colorSettingsSection: some View {
        Section("カラー設定") {
            ColorPicker("背景色", selection: $backgroundColor, supportsOpacity: false)
                .onChange(of: backgroundColor) { _, _ in applySettings() }

            ColorPicker("テキスト色", selection: $textColor, supportsOpacity: false)
                .onChange(of: textColor) { _, _ in applySettings() }
        }
    }

    // MARK: - Memo Selection

    private var memoSelectionSection: some View {
        Section("表示対象") {
            if memos.isEmpty {
                Text("メモがありません")
                    .foregroundStyle(.secondary)
            } else {
                Picker("メモ", selection: $selectedMemoId) {
                    ForEach(memos) { memo in
                        Text(memoDisplayTitle(memo))
                            .tag(Optional(memo.id))
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: selectedMemoId) { _, _ in applySettings() }
            }
        }
    }

    private func memoDisplayTitle(_ memo: Memo) -> String {
        if !memo.title.isEmpty { return memo.title }
        if let firstLine = memo.content.components(separatedBy: .newlines).first, !firstLine.isEmpty {
            return String(firstLine.prefix(30))
        }
        return "新規メモ"
    }

    // MARK: - Preview

    private var selectedMemo: Memo? {
        guard let id = selectedMemoId else { return memos.first }
        return memos.first { $0.id == id } ?? memos.first
    }

    private var previewSection: some View {
        Section("プレビュー") {
            VStack(alignment: .leading, spacing: displayMode == .list ? 6 : 8) {
                let previewFont: Font = {
                    if fontName == "default" {
                        return .system(size: fontSize)
                    }
                    return .custom(fontName, size: fontSize)
                }()

                if displayMode == .single {
                    let memo = selectedMemo
                    if showTitle {
                        Text(memo?.title.isEmpty == false ? memo!.title : "メモのタイトル")
                            .font(previewFont.bold())
                            .foregroundStyle(textColor)
                    }
                    Text(memo?.content.isEmpty == false ? memo!.content : "ここにメモの内容が表示されます。\nウィジェットでの見た目を確認できます。")
                        .font(previewFont)
                        .foregroundStyle(textColor.opacity(showTitle ? 0.8 : 1.0))
                } else {
                    let previewMemos = Array(memos.prefix(5))
                    if previewMemos.isEmpty {
                        Text("メモがありません")
                            .font(previewFont)
                            .foregroundStyle(textColor.opacity(0.5))
                    } else {
                        ForEach(previewMemos) { memo in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color(hex: memo.colorHex))
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.gray.opacity(0.3), lineWidth: 1)
                                    )
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 1) {
                                    if showTitle {
                                        Text(memo.title.isEmpty ? "無題のメモ" : memo.title)
                                            .font(previewFont.bold())
                                            .foregroundStyle(textColor)
                                            .lineLimit(1)
                                    }
                                    Text(memo.content.isEmpty ? " " : memo.content)
                                        .font(.system(size: max(fontSize - 2, 10)))
                                        .foregroundStyle(textColor.opacity(showTitle ? 0.7 : 1.0))
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
    }

    // MARK: - Data

    private func loadSettings() {
        let s = settings
        fontSize = s.fontSize
        fontName = s.fontName
        backgroundColor = Color(hex: s.backgroundColorHex)
        textColor = Color(hex: s.textColorHex)
        displayMode = s.displayModeEnum
        selectedMemoId = s.selectedMemoId
        showTitle = s.showTitle
    }

    private func applySettings() {
        let s = settings
        s.fontSize = fontSize
        s.fontName = fontName
        s.backgroundColorHex = backgroundColor.toHex()
        s.textColorHex = textColor.toHex()
        s.opacity = 1.0
        s.displayModeEnum = displayMode
        s.selectedMemoId = selectedMemoId
        s.showTitle = showTitle
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
