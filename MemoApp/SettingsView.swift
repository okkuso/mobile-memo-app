import SwiftUI
import SwiftData
import WidgetKit

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allSettings: [WidgetSettings]
    @Query(sort: [
        SortDescriptor(\Memo.isPinned, order: .reverse),
        SortDescriptor(\Memo.updatedAt, order: .reverse),
    ]) private var memos: [Memo]

    @State private var fontSize: Double = 14.0
    @State private var fontName: String = "default"
    @State private var backgroundColorHex: String = "#FDFD96"
    @State private var textColorHex: String = "#333333"
    @State private var opacity: Double = 1.0
    @State private var displayMode: DisplayMode = .single
    @State private var selectedMemoId: UUID?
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
            }
            .navigationTitle("設定")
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
        }
    }

    // MARK: - Color Settings

    private var colorSettingsSection: some View {
        Section("カラー設定") {
            VStack(alignment: .leading, spacing: 8) {
                Text("背景色")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                colorGrid(selectedHex: $backgroundColorHex)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("テキスト色")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                colorGrid(selectedHex: $textColorHex)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("不透明度")
                    Spacer()
                    Text("\(Int(opacity * 100))%")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $opacity, in: 0.0...1.0, step: 0.05)
                    .onChange(of: opacity) { _, _ in applySettings() }
            }
        }
    }

    private func colorGrid(selectedHex: Binding<String>) -> some View {
        let allColors = AppConstants.defaultMemoColors + ["#333333", "#666666"]
        return HStack(spacing: 10) {
            ForEach(allColors, id: \.self) { hex in
                Circle()
                    .fill(Color(hex: hex))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary, lineWidth: selectedHex.wrappedValue == hex ? 2.5 : 0.5)
                    )
                    .onTapGesture {
                        selectedHex.wrappedValue = hex
                        applySettings()
                    }
            }
        }
    }

    // MARK: - Memo Selection

    private var memoSelectionSection: some View {
        Section("メモ選択") {
            if memos.isEmpty {
                Text("メモがありません")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(memos) { memo in
                    HStack {
                        Circle()
                            .fill(Color(hex: memo.colorHex))
                            .frame(width: 10, height: 10)

                        Text(memo.title.isEmpty ? (memo.content.components(separatedBy: .newlines).first.map { String($0.prefix(30)) } ?? "新規メモ") : memo.title)
                            .lineLimit(1)

                        Spacer()

                        if selectedMemoId == memo.id {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedMemoId = memo.id
                        applySettings()
                    }
                }
            }
        }
    }

    // MARK: - Preview

    private var previewSection: some View {
        Section("プレビュー") {
            VStack(alignment: .leading, spacing: 8) {
                let previewFont: Font = {
                    if fontName == "default" {
                        return .system(size: fontSize)
                    }
                    return .custom(fontName, size: fontSize)
                }()

                Text("メモのプレビュー")
                    .font(previewFont.bold())
                    .foregroundStyle(Color(hex: textColorHex))

                Text("ここにメモの内容が表示されます。\nウィジェットでの見た目を確認できます。")
                    .font(previewFont)
                    .foregroundStyle(Color(hex: textColorHex))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(hex: backgroundColorHex).opacity(opacity))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
    }

    // MARK: - Data

    private func loadSettings() {
        let s = settings
        fontSize = s.fontSize
        fontName = s.fontName
        backgroundColorHex = s.backgroundColorHex
        textColorHex = s.textColorHex
        opacity = s.opacity
        displayMode = s.displayModeEnum
        selectedMemoId = s.selectedMemoId
    }

    private func applySettings() {
        let s = settings
        s.fontSize = fontSize
        s.fontName = fontName
        s.backgroundColorHex = backgroundColorHex
        s.textColorHex = textColorHex
        s.opacity = opacity
        s.displayModeEnum = displayMode
        s.selectedMemoId = selectedMemoId
        try? modelContext.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
