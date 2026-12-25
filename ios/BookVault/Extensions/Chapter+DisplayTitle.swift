import Foundation

extension Chapter {
    /// The API index orders tracks, including credits, recaps and part headings.
    var displayTitle: String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? String(localized: "Track \(index)") : name
    }
}
