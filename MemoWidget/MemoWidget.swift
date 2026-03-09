import SwiftUI
import WidgetKit

struct MemoWidget: Widget {
    let kind: String = "MemoWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: SelectMemoIntent.self,
            provider: MemoWidgetProvider()
        ) { entry in
            MemoWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("メモウィジェット")
        .description("メモを表示するウィジェット")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct MemoWidgetBundle: WidgetBundle {
    var body: some Widget {
        MemoWidget()
    }
}
