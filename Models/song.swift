import AppKit

struct Song: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var title: String
    var artist: String
    var artwork: NSImage?

    static func == (lhs: Song, rhs: Song) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
