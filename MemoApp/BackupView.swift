import SwiftUI
import SwiftData
import WidgetKit
import UniformTypeIdentifiers

// MARK: - Backup file format

struct MemoBackupFile: Codable {
    static let currentVersion = 1

    var version: Int
    var exportedAt: Date
    var memos: [MemoBackupEntry]
    var widgetSettings: WidgetSettingsBackupEntry?
}

struct MemoBackupEntry: Codable {
    var id: UUID
    var title: String
    var content: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var colorHex: String
    var sortIndex: Int

    init(memo: Memo) {
        id = memo.id
        title = memo.title
        content = memo.content
        createdAt = memo.createdAt
        updatedAt = memo.updatedAt
        isPinned = memo.isPinned
        colorHex = memo.colorHex
        sortIndex = memo.sortIndex
    }

    func apply(to memo: Memo) {
        memo.title = title
        memo.content = content
        memo.createdAt = createdAt
        memo.updatedAt = updatedAt
        memo.isPinned = isPinned
        memo.colorHex = colorHex
        memo.sortIndex = sortIndex
    }

    func makeMemo() -> Memo {
        Memo(
            id: id,
            title: title,
            content: content,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isPinned: isPinned,
            colorHex: colorHex,
            sortIndex: sortIndex
        )
    }
}

struct WidgetSettingsBackupEntry: Codable {
    var fontSize: Double
    var fontName: String
    var backgroundColorHex: String
    var textColorHex: String
    var opacity: Double
    var displayMode: String
    var selectedMemoId: UUID?
    var showTitle: Bool

    init(settings: WidgetSettings) {
        fontSize = settings.fontSize
        fontName = settings.fontName
        backgroundColorHex = settings.backgroundColorHex
        textColorHex = settings.textColorHex
        opacity = settings.opacity
        displayMode = settings.displayMode
        selectedMemoId = settings.selectedMemoId
        showTitle = settings.showTitle
    }

    func apply(to settings: WidgetSettings) {
        settings.fontSize = fontSize
        settings.fontName = fontName
        settings.backgroundColorHex = backgroundColorHex
        settings.textColorHex = textColorHex
        settings.opacity = opacity
        settings.displayMode = displayMode
        settings.selectedMemoId = selectedMemoId
        settings.showTitle = showTitle
    }
}

// MARK: - Backup service

enum BackupError: LocalizedError {
    case unreadableFile
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "ファイルを読み込めませんでした。このアプリで書き出したバックアップファイルを選んでください。"
        case .unsupportedVersion(let version):
            return "このバックアップ(バージョン\(version))は、このバージョンのアプリでは読み込めません。アプリを最新版に更新してください。"
        }
    }
}

struct BackupImportResult {
    var added: Int
    var updated: Int
    var skipped: Int
    var restoredSettings: Bool
}

@MainActor
enum BackupService {
    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func exportFileName(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "MemoBackup-\(formatter.string(from: now)).json"
    }

    /// Serializes all memos and widget settings, writes them to a temporary file, and returns its URL.
    static func exportToTemporaryFile(context: ModelContext) throws -> URL {
        let memos = try context.fetch(FetchDescriptor<Memo>(sortBy: [SortDescriptor(\Memo.createdAt)]))
        let settings = try context.fetch(FetchDescriptor<WidgetSettings>()).first

        let file = MemoBackupFile(
            version: MemoBackupFile.currentVersion,
            exportedAt: Date(),
            memos: memos.map(MemoBackupEntry.init(memo:)),
            widgetSettings: settings.map(WidgetSettingsBackupEntry.init(settings:))
        )
        let data = try encoder.encode(file)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("MemoBackup", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(exportFileName())
        try data.write(to: url, options: .atomic)
        return url
    }

    static func decode(_ data: Data) throws -> MemoBackupFile {
        guard let file = try? decoder.decode(MemoBackupFile.self, from: data) else {
            throw BackupError.unreadableFile
        }
        guard file.version <= MemoBackupFile.currentVersion else {
            throw BackupError.unsupportedVersion(file.version)
        }
        return file
    }

    /// Merges the backup into the store.
    /// - Memos whose id is unknown are added.
    /// - Memos whose id exists are updated only if the backup copy is newer.
    /// - Widget settings are restored when present.
    static func merge(_ file: MemoBackupFile, into context: ModelContext) throws -> BackupImportResult {
        let existing = try context.fetch(FetchDescriptor<Memo>())
        var byId = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var result = BackupImportResult(added: 0, updated: 0, skipped: 0, restoredSettings: false)

        for entry in file.memos {
            if let current = byId[entry.id] {
                if entry.updatedAt > current.updatedAt {
                    entry.apply(to: current)
                    result.updated += 1
                } else {
                    result.skipped += 1
                }
            } else {
                let memo = entry.makeMemo()
                context.insert(memo)
                byId[entry.id] = memo
                result.added += 1
            }
        }

        if let settingsEntry = file.widgetSettings {
            let settings: WidgetSettings
            if let current = try context.fetch(FetchDescriptor<WidgetSettings>()).first {
                settings = current
            } else {
                settings = WidgetSettings()
                context.insert(settings)
            }
            settingsEntry.apply(to: settings)
            result.restoredSettings = true
        }

        try context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return result
    }
}

// MARK: - Settings section

struct BackupSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var memos: [Memo]

    @State private var exportItem: ExportItem?
    @State private var isImporterPresented = false
    @State private var pendingImport: MemoBackupFile?
    @State private var alert: BackupAlert?

    var body: some View {
        Section {
            Button {
                exportBackup()
            } label: {
                Label("バックアップを書き出す", systemImage: "square.and.arrow.up")
            }
            .disabled(memos.isEmpty)

            Button {
                isImporterPresented = true
            } label: {
                Label("バックアップを読み込む", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("バックアップ")
        } footer: {
            Text("すべてのメモとウィジェット設定をJSONファイルとして書き出します。AirDropやファイルAppで新しいiPhoneに送り、「バックアップを読み込む」で復元できます。読み込みは既存のメモを消さず、同じメモは新しい方を残します。")
        }
        .sheet(item: $exportItem) { item in
            ActivityView(items: [item.url])
                .ignoresSafeArea()
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.json, .plainText, .data]
        ) { result in
            handleImporterResult(result)
        }
        .confirmationDialog(
            importConfirmationTitle,
            isPresented: Binding(
                get: { pendingImport != nil },
                set: { if !$0 { pendingImport = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("読み込む") {
                if let file = pendingImport {
                    performImport(file)
                }
                pendingImport = nil
            }
            Button("キャンセル", role: .cancel) {
                pendingImport = nil
            }
        }
        .alert(item: $alert) { alert in
            Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
        }
    }

    private var importConfirmationTitle: String {
        guard let file = pendingImport else { return "" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        let date = formatter.string(from: file.exportedAt)
        return "\(file.memos.count)件のメモを読み込みます(\(date)に書き出し)"
    }

    private func exportBackup() {
        do {
            exportItem = ExportItem(url: try BackupService.exportToTemporaryFile(context: modelContext))
        } catch {
            alert = BackupAlert(title: "書き出しに失敗しました", message: error.localizedDescription)
        }
    }

    private func handleImporterResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                pendingImport = try BackupService.decode(data)
            } catch {
                alert = BackupAlert(title: "読み込みに失敗しました", message: error.localizedDescription)
            }
        case .failure(let error):
            alert = BackupAlert(title: "読み込みに失敗しました", message: error.localizedDescription)
        }
    }

    private func performImport(_ file: MemoBackupFile) {
        do {
            let result = try BackupService.merge(file, into: modelContext)
            var lines = [
                "追加: \(result.added)件",
                "更新: \(result.updated)件",
                "変更なし: \(result.skipped)件",
            ]
            if result.restoredSettings {
                lines.append("ウィジェット設定を復元しました")
            }
            alert = BackupAlert(title: "読み込みが完了しました", message: lines.joined(separator: "\n"))
        } catch {
            alert = BackupAlert(title: "読み込みに失敗しました", message: error.localizedDescription)
        }
    }
}

private struct BackupAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct ExportItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

// MARK: - Share sheet wrapper

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
