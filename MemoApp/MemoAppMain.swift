import SwiftUI
import SwiftData

@main
struct MemoAppMain: App {
    let modelContainer: ModelContainer

    @State private var selectedMemoId: UUID?
    @State private var navigateToMemo: Bool = false

    init() {
        self.modelContainer = SharedDataManager.shared.modelContainer
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                MemoListView(selectedMemoId: $selectedMemoId, navigateToMemo: $navigateToMemo)
                    .tabItem {
                        Label("メモ一覧", systemImage: "note.text")
                    }

                SettingsView()
                    .tabItem {
                        Label("ウィジェット設定", systemImage: "gearshape")
                    }
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
        .modelContainer(modelContainer)
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == AppConstants.widgetDeepLinkScheme,
              url.host == "memo",
              let idString = url.pathComponents.last,
              let id = UUID(uuidString: idString) else {
            return
        }
        selectedMemoId = id
        navigateToMemo = true
    }
}
