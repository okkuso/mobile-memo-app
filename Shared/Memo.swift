import Foundation
import SwiftData

@Model
final class Memo {
    var id: UUID
    var title: String
    var content: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var colorHex: String
    var sortIndex: Int

    init(
        id: UUID = UUID(),
        title: String = "",
        content: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isPinned: Bool = false,
        colorHex: String = "#FFFFFF",
        sortIndex: Int = 0
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isPinned = isPinned
        self.colorHex = colorHex
        self.sortIndex = sortIndex
    }
}
