import SwiftUI
import SwiftData
import WidgetKit

enum MemoSortMode: String, CaseIterable {
    case updatedAt = "updatedAt"
    case title = "title"
    case manual = "manual"

    var label: String {
        switch self {
        case .updatedAt: return "更新日時"
        case .title: return "タイトル順"
        case .manual: return "手動"
        }
    }

    var icon: String {
        switch self {
        case .updatedAt: return "clock"
        case .title: return "textformat.abc"
        case .manual: return "hand.draw"
        }
    }
}

struct MemoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Memo.updatedAt, order: .reverse) private var memos: [Memo]

    @Binding var selectedMemoId: UUID?
    @Binding var navigateToMemo: Bool

    @State private var searchText: String = ""
    @State private var path = NavigationPath()
    @AppStorage("memoSortMode") private var sortMode: MemoSortMode = .updatedAt

    init(selectedMemoId: Binding<UUID?>, navigateToMemo: Binding<Bool>) {
        _selectedMemoId = selectedMemoId
        _navigateToMemo = navigateToMemo
    }

    private var sortedMemos: [Memo] {
        let base = memos.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            switch sortMode {
            case .manual:
                return a.sortIndex < b.sortIndex
            case .updatedAt:
                return a.updatedAt > b.updatedAt
            case .title:
                return a.title.localizedCompare(b.title) == .orderedAscending
            }
        }
        return base
    }

    private var filteredMemos: [Memo] {
        let base = sortedMemos
        if searchText.isEmpty {
            return base
        }
        return base.filter { memo in
            memo.title.localizedCaseInsensitiveContains(searchText)
            || memo.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if memos.isEmpty {
                        ContentUnavailableView(
                            "メモがありません",
                            systemImage: "note.text",
                            description: Text("右下の＋ボタンからメモを作成しましょう")
                        )
                    } else if filteredMemos.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    } else {
                        List {
                            ForEach(filteredMemos) { memo in
                                ZStack {
                                    NavigationLink(value: memo.id) { EmptyView() }
                                        .opacity(0)
                                    MemoRowView(memo: memo)
                                }
                                .listRowBackground(Color(hex: memo.colorHex).opacity(0.3))
                                .swipeActions(edge: .leading) {
                                    Button {
                                        togglePin(memo)
                                    } label: {
                                        Label(memo.isPinned ? "ピン解除" : "ピン留め",
                                              systemImage: memo.isPinned ? "pin.slash" : "pin")
                                    }
                                    .tint(.orange)
                                }
                            }
                            .onDelete(perform: deleteMemos)
                            .onMove(perform: sortMode == .manual ? moveMemos : nil)
                        }
                        .listStyle(.plain)
                    }
                }

                // Floating action buttons
                VStack(spacing: 12) {
                    Menu {
                        ForEach(MemoSortMode.allCases, id: \.self) { mode in
                            Button {
                                sortMode = mode
                            } label: {
                                Label(mode.label, systemImage: mode.icon)
                                if sortMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(Color.gray)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                    }

                    Button(action: createNewMemo) {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(Color.orange)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                    }
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
            }
            .navigationTitle("メモ一覧")
            .searchable(text: $searchText, prompt: "メモを検索")
            .navigationDestination(for: UUID.self) { memoId in
                MemoEditorView(memoId: memoId)
            }
            .onChange(of: navigateToMemo) { _, shouldNavigate in
                if shouldNavigate, let id = selectedMemoId {
                    path = NavigationPath([id])
                    navigateToMemo = false
                }
            }
        }
    }

    private func createNewMemo() {
        let memo = Memo(sortIndex: memos.count)
        modelContext.insert(memo)
        try? modelContext.save()
        WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
        path.append(memo.id)
    }

    private func togglePin(_ memo: Memo) {
        memo.isPinned.toggle()
        try? modelContext.save()
        WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
    }

    private func deleteMemos(at offsets: IndexSet) {
        for index in offsets {
            let memo = filteredMemos[index]
            modelContext.delete(memo)
        }
        try? modelContext.save()
        WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
    }

    private func moveMemos(from source: IndexSet, to destination: Int) {
        var list = filteredMemos
        list.move(fromOffsets: source, toOffset: destination)
        for (index, memo) in list.enumerated() {
            memo.sortIndex = index
        }
        try? modelContext.save()
        WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
    }
}

private struct MemoRowView: View {
    let memo: Memo

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                Spacer()

                if memo.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Text(memo.updatedAt, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !contentPreview.isEmpty {
                Text(contentPreview)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }

    private var contentPreview: String {
        let firstLine = memo.content.components(separatedBy: .newlines).first ?? ""
        return String(firstLine.prefix(50))
    }

    private var displayTitle: String {
        if !memo.title.isEmpty {
            return memo.title
        }
        if !memo.content.isEmpty {
            let firstLine = memo.content.components(separatedBy: .newlines).first ?? ""
            return String(firstLine.prefix(30))
        }
        return "新規メモ"
    }
}
