import SwiftUI
import SwiftData

struct MemoEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let memoId: UUID

    @State private var title: String = ""
    @State private var content: String = ""
    @State private var colorHex: String = "#FDFD96"
    @State private var isPinned: Bool = false
    @State private var showDeleteConfirmation: Bool = false
    @State private var memo: Memo?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TextField("タイトル", text: $title)
                    .font(.title2.bold())
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)

                Divider()
                    .padding(.horizontal, 16)

                ZStack(alignment: .topLeading) {
                    if content.isEmpty {
                        Text("メモを入力...")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                    }

                    TextEditor(text: $content)
                        .scrollContentBackground(.hidden)
                        .background(.clear)
                        .frame(minHeight: 300)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                }

                colorPickerSection
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
            }
        }
        .background(Color(hex: colorHex).opacity(0.25))
        .navigationTitle("メモ編集")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 16) {
                    Button(action: togglePin) {
                        Image(systemName: isPinned ? "pin.fill" : "pin")
                            .foregroundStyle(isPinned ? .orange : .secondary)
                    }

                    Button(role: .destructive, action: { showDeleteConfirmation = true }) {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }
            }
        }
        .confirmationDialog("このメモを削除しますか？", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("削除", role: .destructive) {
                deleteMemo()
            }
            Button("キャンセル", role: .cancel) {}
        }
        .onAppear {
            loadMemo()
        }
        .onChange(of: title) { _, _ in
            saveChanges()
        }
        .onChange(of: content) { _, _ in
            saveChanges()
        }
        .onChange(of: colorHex) { _, _ in
            saveChanges()
        }
    }

    private var colorPickerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("カラー")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                ForEach(AppConstants.defaultMemoColors, id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary, lineWidth: colorHex == hex ? 2.5 : 0.5)
                        )
                        .onTapGesture {
                            colorHex = hex
                        }
                }
            }
        }
    }

    private func loadMemo() {
        let descriptor = FetchDescriptor<Memo>(
            predicate: #Predicate<Memo> { $0.id == memoId }
        )
        if let found = try? modelContext.fetch(descriptor).first {
            memo = found
            title = found.title
            content = found.content
            colorHex = found.colorHex
            isPinned = found.isPinned
        }
    }

    private func saveChanges() {
        guard let memo else { return }
        memo.title = title
        memo.content = content
        memo.colorHex = colorHex
        memo.isPinned = isPinned
        memo.updatedAt = Date()
        try? modelContext.save()
    }

    private func togglePin() {
        isPinned.toggle()
        saveChanges()
    }

    private func deleteMemo() {
        if let memo {
            modelContext.delete(memo)
            try? modelContext.save()
        }
        dismiss()
    }
}
