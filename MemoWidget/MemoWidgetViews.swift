import SwiftUI
import WidgetKit

// MARK: - Font Helper

private func widgetFont(name: String, size: Double, weight: Font.Weight = .regular) -> Font {
    if name == "default" {
        return .system(size: CGFloat(size), weight: weight)
    }
    return .custom(name, size: CGFloat(size))
}

// MARK: - Main Entry View

struct MemoWidgetEntryView: View {
    var entry: MemoWidgetEntry

    @Environment(\.widgetFamily) var widgetFamily

    private var displayMode: DisplayMode {
        DisplayMode(rawValue: entry.settings.displayMode) ?? .single
    }

    var body: some View {
        Group {
            switch displayMode {
            case .single:
                singleMemoView
            case .list:
                listMemoView
            }
        }
        .containerBackground(for: .widget) {
            Color(hex: entry.settings.backgroundColorHex)
                .opacity(entry.settings.opacity)
        }
    }

    // MARK: - Single Memo Mode

    @ViewBuilder
    private var singleMemoView: some View {
        if let memo = entry.selectedMemo {
            Link(destination: URL(string: "\(AppConstants.widgetDeepLinkScheme)://memo/\(memo.id)")!) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(memo.title)
                        .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize + 2, weight: .bold))
                        .foregroundStyle(Color(hex: entry.settings.textColorHex))
                        .lineLimit(singleTitleLineLimit)

                    Text(memo.content)
                        .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                        .foregroundStyle(Color(hex: entry.settings.textColorHex).opacity(0.8))
                        .lineLimit(singleContentLineLimit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            emptyStateView
        }
    }

    private var singleTitleLineLimit: Int {
        switch widgetFamily {
        case .systemSmall: return 1
        case .systemMedium: return 1
        case .systemLarge: return 2
        default: return 1
        }
    }

    private var singleContentLineLimit: Int {
        switch widgetFamily {
        case .systemSmall: return 3
        case .systemMedium: return 4
        case .systemLarge: return 12
        default: return 3
        }
    }

    // MARK: - List Mode

    @ViewBuilder
    private var listMemoView: some View {
        let memos = Array(entry.memos.prefix(listItemCount))
        if memos.isEmpty {
            emptyStateView
        } else {
            VStack(alignment: .leading, spacing: listSpacing) {
                ForEach(memos, id: \.id) { memo in
                    Link(destination: URL(string: "\(AppConstants.widgetDeepLinkScheme)://memo/\(memo.id)")!) {
                        listRow(for: memo)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func listRow(for memo: MemoEntryData) -> some View {
        switch widgetFamily {
        case .systemSmall:
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: memo.colorHex))
                    .frame(width: 8, height: 8)
                Text(memo.title)
                    .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                    .foregroundStyle(Color(hex: entry.settings.textColorHex))
                    .lineLimit(1)
            }
        default:
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: memo.colorHex))
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(memo.title)
                        .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize, weight: .bold))
                        .foregroundStyle(Color(hex: entry.settings.textColorHex))
                        .lineLimit(1)
                    Text(memo.content)
                        .font(widgetFont(name: entry.settings.fontName, size: max(entry.settings.fontSize - 2, 10)))
                        .foregroundStyle(Color(hex: entry.settings.textColorHex).opacity(0.7))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var listItemCount: Int {
        switch widgetFamily {
        case .systemSmall: return 3
        case .systemMedium: return 5
        case .systemLarge: return 8
        default: return 3
        }
    }

    private var listSpacing: CGFloat {
        switch widgetFamily {
        case .systemSmall: return 6
        case .systemMedium: return 6
        case .systemLarge: return 6
        default: return 6
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            Image(systemName: "note.text")
                .font(.system(size: 24))
                .foregroundStyle(Color(hex: entry.settings.textColorHex).opacity(0.5))
            Text("メモがありません")
                .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                .foregroundStyle(Color(hex: entry.settings.textColorHex).opacity(0.5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
