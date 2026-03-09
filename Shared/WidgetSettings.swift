import Foundation
import SwiftData

enum DisplayMode: String, Codable, CaseIterable {
    case single = "single"
    case list = "list"

    var label: String {
        switch self {
        case .single: return "単一メモ"
        case .list: return "メモリスト"
        }
    }
}

@Model
final class WidgetSettings {
    var id: UUID
    var fontSize: Double
    var fontName: String
    var backgroundColorHex: String
    var textColorHex: String
    var opacity: Double
    var displayMode: String
    var selectedMemoId: UUID?
    var showTitle: Bool

    init(
        id: UUID = UUID(),
        fontSize: Double = 14.0,
        fontName: String = "default",
        backgroundColorHex: String = "#FDFD96",
        textColorHex: String = "#333333",
        opacity: Double = 1.0,
        displayMode: DisplayMode = .single,
        selectedMemoId: UUID? = nil,
        showTitle: Bool = true
    ) {
        self.id = id
        self.fontSize = fontSize
        self.fontName = fontName
        self.backgroundColorHex = backgroundColorHex
        self.textColorHex = textColorHex
        self.opacity = opacity
        self.displayMode = displayMode.rawValue
        self.selectedMemoId = selectedMemoId
        self.showTitle = showTitle
    }

    var displayModeEnum: DisplayMode {
        get { DisplayMode(rawValue: displayMode) ?? .single }
        set { displayMode = newValue.rawValue }
    }
}
