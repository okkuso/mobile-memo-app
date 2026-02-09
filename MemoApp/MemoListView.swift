import SwiftUI
import SwiftData

struct MemoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [
        SortDescriptor(\Memo.isPinned, order: .reverse),
        SortDescriptor(\Memo.updatedAt, order: .reverse),
    ]) private var memos: [Memo]

    @Binding var selectedMemoId: UUID?
    @Binding var navigateToMemo: Bool

    @State private var searchText: String = ""
    @State private var path = NavigationPath()

    private var filteredMemos: [Memo] {
        if searchText.isEmpty {
            return memos
        }
        return memos.filter { memo in
            memo.title.localizedCaseInsensitiveContains(searchText)
            || memo.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if memos.isEmpty {
                    ContentUnavailableView(
                        "メモがありません",
                        systemImage: "note.text",
                        description: Text("右上の＋ボタンからメモを作成しましょう")
                    )
                } else if filteredMemos.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        ForEach(filteredMemos) { memo in
                            NavigationLink(value: memo.id) {
                                MemoRowView(memo: memo)
                            }
                            .listRowBackground(Color(hex: memo.colorHex).opacity(0.3))
                        }
                        .onDelete(perform: deleteMemos)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("メモ")
            .searchable(text: $searchText, prompt: "メモを検索")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: createNewMemo) {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { memoId in
                MemoEditorView(memoId: memoId)
            }
            .onChange(of: navigateToMemo) { _, shouldNavigate in
                if shouldNavigate, let id = selectedMemoId {
                    path.append(id)
                    navigateToMemo = false
                }
            }
        }
    }

    private func createNewMemo() {
        let memo = Memo()
        modelContext.insert(memo)
        try? modelContext.save()
        path.append(memo.id)
    }

    private func deleteMemos(at offsets: IndexSet) {
        for index in offsets {
            let memo = filteredMemos[index]
            modelContext.delete(memo)
        }
        try? modelContext.save()
    }
}

private struct MemoRowView: View {
    let memo: Memo

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: memo.colorHex))
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 4) {
                Text(displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                Text(memo.updatedAt, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if memo.isPinned {
                Image(systemName: "pin.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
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
