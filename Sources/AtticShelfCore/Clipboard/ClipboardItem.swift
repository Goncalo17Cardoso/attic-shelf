import CryptoKit
import Foundation

public struct ClipboardItem: Codable, Identifiable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case text, image }

    public let id: UUID
    public let kind: Kind
    public let text: String?
    /// File name inside the images folder; nil for text or for images too big to keep on disk.
    public let imageFile: String?
    public let contentHash: String
    public var pinned: Bool
    public var copiedAt: Date

    public init(id: UUID = UUID(), kind: Kind, text: String?, imageFile: String?, contentHash: String, pinned: Bool = false, copiedAt: Date = Date()) {
        self.id = id
        self.kind = kind
        self.text = text
        self.imageFile = imageFile
        self.contentHash = contentHash
        self.pinned = pinned
        self.copiedAt = copiedAt
    }

    public static func text(_ value: String, pinned: Bool = false) -> ClipboardItem {
        ClipboardItem(kind: .text, text: value, imageFile: nil, contentHash: hash(Data(value.utf8)), pinned: pinned)
    }

    public static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
