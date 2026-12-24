#!/usr/bin/env swift
//
// Render the BookVault hardcover artwork for iOS and its Settings picker.
// Usage: swift ios/scripts/generate-app-icons.swift (requires librsvg and ImageMagick).
//
import Foundation

struct IconPalette {
    let name: String
    let field: [String]
    let cloth: [String]
}

// The SVG carries the primary blue palette. Alternate icons keep the ivory
// cover and use a distinct field and cloth binding at even the smallest size.
let alternates = [
    IconPalette(name: "Indigo", field: ["575D9D", "393D76", "24284D"], cloth: ["DBDEFF", "ADB4F6", "838BDD"]),
    IconPalette(name: "Purple", field: ["895A96", "61416C", "392641"], cloth: ["F5D8F7", "DDA9E5", "B775C3"]),
    IconPalette(name: "Teal", field: ["397F83", "24595B", "183B40"], cloth: ["C3F6E8", "83DEC9", "4BB39E"]),
    IconPalette(name: "Green", field: ["567C48", "365A3B", "233C2A"], cloth: ["E2F2BD", "B4D98C", "86B760"]),
    IconPalette(name: "Orange", field: ["AB6B3D", "78482D", "4D3023"], cloth: ["FFE5B7", "F5BC7B", "D7904E"]),
    IconPalette(name: "Red", field: ["AC575E", "7B3844", "4E2632"], cloth: ["FFDFD5", "F4AAA4", "DA7878"]),
    IconPalette(name: "Graphite", field: ["6C7179", "484C53", "2D3036"], cloth: ["E0E3E7", "BDC3CA", "8C959F"])
]

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let artwork = root.deletingLastPathComponent().appendingPathComponent("docs/design/app-icon/bookvault-concept.svg")
let assets = root.appendingPathComponent("BookVault/Assets.xcassets")
let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: temporary) }

func run(_ command: String, _ args: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [command] + args
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NSError(domain: command, code: Int(process.terminationStatus))
    }
}

func stylesheet(for palette: IconPalette) -> String {
    var rules = ["#ribbon { fill: #\(palette.field[1]); }", "#wave { stroke: #\(palette.field[2]); }",
                 "#seam { stroke: #\(palette.cloth[2]); }"]
    for (id, colors) in [("navy", palette.field), ("cloth", palette.cloth)] {
        for (index, color) in colors.enumerated() {
            rules.append("#\(id) stop:nth-child(\(index + 1)) { stop-color: #\(color); }")
        }
    }
    return rules.joined(separator: "\n")
}

let previewManifest = """
{
  "images": [{ "filename": "preview.png", "idiom": "universal" }],
  "info": { "author": "xcode", "version": 1 }
}
"""

for name in ["Blue"] + alternates.map(\.name) {
    let rendered = temporary.appendingPathComponent("icon.png")
    var args = [artwork.path, "--output", rendered.path]
    if let palette = alternates.first(where: { $0.name == name }) {
        let css = temporary.appendingPathComponent("variant.css")
        try stylesheet(for: palette).write(to: css, atomically: true, encoding: .utf8)
        args += ["--stylesheet", css.path]
    }
    try run("rsvg-convert", args)
    let iconSet = name == "Blue" ? "AppIcon" : "AppIcon-\(name)"
    let icon = assets.appendingPathComponent("\(iconSet).appiconset/AppIcon.png")
    try run("magick", [rendered.path, "-alpha", "off", "-strip", "-define", "png:color-type=2", icon.path])
    let preview = assets.appendingPathComponent("IconPreview-\(name).imageset")
    try FileManager.default.createDirectory(at: preview, withIntermediateDirectories: true)
    try run("magick", [icon.path, "-resize", "96x96", "-strip", preview.appendingPathComponent("preview.png").path])
    try (previewManifest + "\n").write(to: preview.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
}
