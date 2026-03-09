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
    @Environment(\.widgetRenderingMode) var renderingMode

    private var displayMode: DisplayMode {
        DisplayMode(rawValue: entry.settings.displayMode) ?? .single
    }

    private var isAccented: Bool {
        renderingMode == .accented
    }

    private var textColor: Color {
        isAccented ? .primary : Color(hex: entry.settings.textColorHex)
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
            if isAccented {
                Color.clear
            } else {
                Color(hex: entry.settings.backgroundColorHex)
            }
        }
    }

    // MARK: - Single Memo Mode

    @ViewBuilder
    private var singleMemoView: some View {
        if let memo = entry.selectedMemo {
            Link(destination: URL(string: "\(AppConstants.widgetDeepLinkScheme)://memo/\(memo.id)")!) {
                VStack(alignment: .leading, spacing: 2) {
                    if entry.settings.showTitle {
                        Text(memo.title)
                            .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize, weight: .bold))
                            .foregroundStyle(textColor)
                            .widgetAccentable()
                            .lineLimit(singleTitleLineLimit)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    GeometryReader { geo in
                        let lineHeight = entry.settings.fontSize + 4
                        let maxLines = max(Int(geo.size.height / lineHeight), 1)
                        let lines = memo.content.components(separatedBy: .newlines)

                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(0..<min(lines.count, maxLines), id: \.self) { i in
                                Text(lines[i].isEmpty ? " " : lines[i])
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                        }
                        .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                        .foregroundStyle(textColor.opacity(entry.settings.showTitle && !isAccented ? 0.8 : (isAccented ? 0.7 : 1.0)))
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)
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
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private func listRow(for memo: MemoEntryData) -> some View {
        switch widgetFamily {
        case .systemSmall:
            HStack(spacing: 6) {
                Circle()
                    .fill(isAccented ? .primary.opacity(0.5) : Color(hex: memo.colorHex))
                    .frame(width: 8, height: 8)
                Text(entry.settings.showTitle ? memo.title : memo.content)
                    .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                    .foregroundStyle(textColor)
                    .lineLimit(1)
            }
        default:
            HStack(spacing: 8) {
                Circle()
                    .fill(isAccented ? .primary.opacity(0.5) : Color(hex: memo.colorHex))
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    if entry.settings.showTitle {
                        Text(memo.title)
                            .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize, weight: .bold))
                            .foregroundStyle(textColor)
                            .widgetAccentable()
                            .lineLimit(1)
                    }
                    Text(memo.content)
                        .font(widgetFont(name: entry.settings.fontName, size: entry.settings.showTitle ? max(entry.settings.fontSize - 2, 10) : entry.settings.fontSize))
                        .foregroundStyle(textColor.opacity(entry.settings.showTitle ? 0.7 : 1.0))
                        .lineLimit(entry.settings.showTitle ? 1 : 2)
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
                .foregroundStyle(textColor.opacity(0.5))
            Text("メモがありません")
                .font(widgetFont(name: entry.settings.fontName, size: entry.settings.fontSize))
                .foregroundStyle(textColor.opacity(0.5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }
}
