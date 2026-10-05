import SwiftUI
import SwiftData
import WidgetKit
import UIKit

extension UIResponder {
    // Walks the view hierarchy: on iOS 27, sendAction(to: nil) from a keyboard toolbar button
    // no longer reaches the first responder, so that lookup always came back nil.
    static var currentFirstResponder: UIResponder? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows {
            if let responder = firstResponder(in: window) {
                return responder
            }
        }
        return nil
    }

    private static func firstResponder(in view: UIView) -> UIView? {
        if view.isFirstResponder {
            return view
        }
        for subview in view.subviews {
            if let responder = firstResponder(in: subview) {
                return responder
            }
        }
        return nil
    }
}

struct MemoEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    let memoId: UUID

    @State private var title: String = ""
    @State private var content: String = ""
    @State private var colorHex: String = "#FDFD96"
    @State private var showDeleteConfirmation: Bool = false
    @State private var memo: Memo?
    @State private var showCopied: Bool = false
    @State private var showColorSheet: Bool = false

    var body: some View {
        ZStack {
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
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                }
            }

            // Toast message
            if showCopied {
                VStack {
                    Text("全文コピーしました")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.75))
                        .clipShape(Capsule())
                        .transition(.move(edge: .top).combined(with: .opacity))

                    Spacer()
                }
                .padding(.top, 8)
                .animation(.easeInOut(duration: 0.3), value: showCopied)
            }
        }
        .background(Color(hex: colorHex).opacity(0.25))
        .navigationTitle("メモ編集")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        UIPasteboard.general.string = content
                        showCopied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            showCopied = false
                        }
                    } label: {
                        Label("全文コピー", systemImage: "doc.on.doc")
                    }

                    Button {
                        showColorSheet = true
                    } label: {
                        Label("背景色", systemImage: "paintpalette")
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("削除", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Button {
                    insertTextAtCursor("■")
                } label: {
                    Text("■")
                        .font(.title3.bold())
                }
                Button {
                    insertTextAtCursor("・")
                } label: {
                    Text("・")
                        .font(.title3.bold())
                }
                Button {
                    insertTextAtCursor("→")
                } label: {
                    Text("→")
                        .font(.title3)
                }
                Spacer()
                Button("完了") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .confirmationDialog("このメモを削除しますか？", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("削除", role: .destructive) {
                deleteMemo()
            }
            Button("キャンセル", role: .cancel) {}
        }
        .sheet(isPresented: $showColorSheet) {
            VStack(spacing: 16) {
                Text("背景色")
                    .font(.headline)
                    .padding(.top, 20)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: 16) {
                    ForEach(AppConstants.defaultMemoColors, id: \.self) { hex in
                        VStack(spacing: 6) {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 44, height: 44)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.primary, lineWidth: colorHex == hex ? 2.5 : 0.5)
                                )
                                .overlay {
                                    if colorHex == hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                    }
                                }

                            Text(colorName(hex))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .onTapGesture {
                            colorHex = hex
                            showColorSheet = false
                        }
                    }
                }
                .padding(.horizontal, 24)

                Spacer()
            }
            .presentationDetents([.height(200)])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            loadMemo()
        }
        .onDisappear {
            WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
            }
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

    private func loadMemo() {
        let descriptor = FetchDescriptor<Memo>(
            predicate: #Predicate<Memo> { $0.id == memoId }
        )
        if let found = try? modelContext.fetch(descriptor).first {
            memo = found
            title = found.title
            content = found.content
            colorHex = found.colorHex
        }
    }

    private func saveChanges() {
        guard let memo else { return }
        memo.title = title
        memo.content = content
        memo.colorHex = colorHex
        memo.updatedAt = Date()
        try? modelContext.save()
    }

    private func colorName(_ hex: String) -> String {
        switch hex {
        case "#FFFFFF": return "ホワイト"
        case "#FDFD96": return "イエロー"
        case "#FFB3BA": return "ピンク"
        case "#BAFFC9": return "グリーン"
        case "#BAE1FF": return "ブルー"
        case "#E8BAFF": return "パープル"
        case "#FFE4BA": return "オレンジ"
        default: return hex
        }
    }

    private func insertTextAtCursor(_ text: String) {
        // UIKeyInput covers both the body (UITextView) and the title (UITextField)
        if let input = UIResponder.currentFirstResponder as? UIKeyInput {
            input.insertText(text)
        } else {
            content.append(text)
        }
    }

    private func deleteMemo() {
        if let memo {
            modelContext.delete(memo)
            try? modelContext.save()
            WidgetCenter.shared.reloadTimelines(ofKind: "MemoWidget")
        }
        dismiss()
    }
}
