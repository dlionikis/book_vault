// Color palette checks against the real player, settings, and playback speed sheet.
import CoreImage
import XCTest

@MainActor
final class PaletteUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testForestLightPlayerAndSheet() throws {
        try verifyPlayer(palette: "forest", appearance: "Light", expectedFill: [20, 96, 71])
    }

    func testPlumDarkPlayerAndSheet() throws {
        try verifyPlayer(palette: "plum", appearance: "Dark", expectedFill: [229, 170, 237])
    }

    private func verifyPlayer(palette: String, appearance: String, expectedFill: [UInt8]) throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "--uitesting", "--harness-now-playing",
            "-selectedTheme", appearance, "-selectedPalette", palette
        ]
        app.launch()
        let speed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Playback speed,")).firstMatch
        XCTAssertTrue(speed.waitForExistence(timeout: 15))
        let timeline = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Chapter position'")).firstMatch
        try verifyTimelineContrast(timeline)
        attach(app.screenshot(), "\(palette)-\(appearance)-player")
        speed.tap()

        let apply = app.buttons["Apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        try verifyFill(of: apply, expected: expectedFill)
        attach(app.screenshot(), "\(palette)-\(appearance)-speed-sheet")
    }

    func testChangePaletteInOfflineSettingsAndRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--harness-library", "--harness-offline"]
        app.launch()
        openSettings(in: app)
        app.buttons["Light"].tap()
        selectPalette("Classic Blue", in: app)
        selectPalette("Copper", in: app)
        let settings = app.screenshot()
        try verifyColor([229, 214, 204], coversAtLeast: 0.05, of: settings)
        try verifyColor([247, 242, 239], coversAtLeast: 0.05, of: settings)
        attach(settings, "copper-offline-settings")
        app.buttons[A11yID.Settings.defaultSpeed].tap()
        let apply = app.buttons["Apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        try verifyFill(of: apply, expected: [135, 68, 25])

        app.terminate()
        app.launch()
        openSettings(in: app)
        XCTAssertEqual(app.buttons[A11yID.Settings.colorPalette].value as? String, "Copper")
        XCTAssertTrue(app.buttons["Light"].isSelected)
        // Restore the standard simulator preferences after the persistence check.
        selectPalette("Classic Blue", in: app)
        app.buttons["System"].tap()
    }

    func testForestOfflineLibraryAndBookDetail() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "--uitesting", "--harness-library", "--harness-offline",
            "-selectedTheme", "Dark", "-selectedPalette", "forest", "-libraryViewMode", "Books"
        ]
        app.launch()
        let library = app.tabBars.buttons["Library"]
        XCTAssertTrue(library.waitForExistence(timeout: 10))
        library.tap()
        let book = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", A11yID.bookCellPrefix)).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10))
        let libraryScreen = app.screenshot()
        try verifyColor([21, 35, 28], coversAtLeast: 0.10, of: libraryScreen)
        attach(libraryScreen, "forest-Dark-library")
        book.tap()
        let play = app.buttons[A11yID.BookDetail.play]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        if !play.isHittable { app.swipeUp() }
        try verifyFill(of: play, expected: [132, 219, 175])
        attach(app.screenshot(), "forest-Dark-book-detail")
    }

    func testCopperSearchShortcutsAndSelectedTab() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--harness-library", "-selectedTheme", "Light", "-selectedPalette", "copper"]
        app.launch()
        let catalog = app.tabBars.buttons["Catalog"]
        XCTAssertTrue(catalog.waitForExistence(timeout: 10))
        catalog.tap()
        XCTAssertTrue(app.navigationBars["Catalog"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Browse"].exists)

        let search = app.buttons["Search catalog"]
        let picker = app.segmentedControls.firstMatch
        XCTAssertLessThanOrEqual(search.frame.maxY, picker.frame.minY)
        picker.buttons["Series"].tap()
        search.tap()
        for title in ["Recently Added", "Authors", "Narrators", "Categories"] {
            XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5), title)
        }
        let recent = app.buttons["Recently Added"]
        XCTAssertTrue(recent.isHittable)
        XCTAssertLessThanOrEqual(recent.frame.maxY, app.buttons[A11yID.MiniPlayer.playPause].frame.minY)
        XCTAssertTrue(catalog.isSelected)
        let screen = app.screenshot()
        try verifyColor([229, 214, 204], coversAtLeast: 0.15, of: screen)
        try verifyColor([247, 242, 239], coversAtLeast: 0.01, of: screen)
        try verifyColor([81, 41, 15], coversAtLeast: 0.0001, of: screen)
        attach(screen, "copper-Light-search")
        app.navigationBars["Search"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.buttons["Series"].isSelected)
        picker.buttons["Books"].tap()
    }

    func testSettingsShowsAllAlternateIconPreviewsAndSavedSelection() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--harness-library", "--harness-offline", "-selectedAppIcon", "Purple"]
        app.launch()
        openSettings(in: app)
        for name in ["Blue", "Indigo", "Purple", "Teal", "Green", "Orange", "Red", "Graphite"] {
            let button = app.buttons["\(name) icon"]
            XCTAssertTrue(button.isHittable)
            XCTAssertEqual(button.isSelected, name == "Purple")
        }
        attach(app.screenshot(), "alternate-icon-previews")
    }

    private func openSettings(in app: XCUIApplication) {
        XCTAssertFalse(app.navigationBars["Library"].buttons["Settings"].exists)
        let settings = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.buttons[A11yID.Settings.colorPalette].waitForExistence(timeout: 5))
    }

    private func selectPalette(_ name: String, in app: XCUIApplication) {
        app.buttons[A11yID.Settings.colorPalette].tap()
        app.buttons[name].tap()
    }

    /// Compare both parts of the actual track with the unobstructed background
    /// just below them. The inactive track is outlined, so sample its upper edge.
    private func verifyTimelineContrast(_ timeline: XCUIElement) throws {
        let screenshot = timeline.screenshot().image
        let image = try CIImage(cgImage: XCTUnwrap(screenshot.cgImage))
        let context = CIContext()
        func luminance(x: CGFloat, offset: CGFloat) -> Double {
            let pixel = CGRect(x: floor(image.extent.width * x), y: floor(image.extent.midY + offset * screenshot.scale), width: 1, height: 1)
            var rgb = [UInt8](repeating: 0, count: 4)
            context.render(image, toBitmap: &rgb, rowBytes: 4, bounds: pixel, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
            let linear = rgb.prefix(3).map {
                let value = Double($0) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        for (x, offset) in [(0.05, 0.0), (0.75, 2.0)] {
            let track = luminance(x: x, offset: offset)
            let background = luminance(x: x, offset: -12)
            XCTAssertGreaterThanOrEqual((max(track, background) + 0.05) / (min(track, background) + 0.05), 3)
        }
    }

    /// Sample inside the filled button, away from the rounded edges and its centered text.
    private func verifyFill(of button: XCUIElement, expected: [UInt8]) throws {
        let image = try CIImage(cgImage: XCTUnwrap(button.screenshot().image.cgImage))
        let sample = CGRect(x: floor(image.extent.width / 4), y: floor(image.extent.midY), width: 1, height: 1)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CIContext()
        context.render(
            image,
            toBitmap: &pixel,
            rowBytes: 4,
            bounds: sample,
            format: .RGBA8,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )
        for (actual, wanted) in zip(pixel, expected) {
            XCTAssertEqual(Double(actual), Double(wanted), accuracy: 5, "Rendered fill \(pixel), expected \(expected)")
        }
    }

    /// Measure area instead of a fixed coordinate so different safe areas and font sizes work.
    private func verifyColor(_ rgb: [UInt8], coversAtLeast fraction: Double, of screenshot: XCUIScreenshot) throws {
        let image = try CIImage(cgImage: XCTUnwrap(screenshot.image.cgImage))
            .transformed(by: CGAffineTransform(scaleX: 0.5, y: 0.5))
        let bounds = image.extent.integral
        let width = Int(bounds.width)
        let count = width * Int(bounds.height)
        var pixels = [UInt8](repeating: 0, count: count * 4)
        CIContext().render(image, toBitmap: &pixels, rowBytes: width * 4, bounds: bounds,
                           format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        let matches = stride(from: 0, to: pixels.count, by: 4).count { offset in
            (0 ..< 3).allSatisfy { abs(Int(pixels[offset + $0]) - Int(rgb[$0])) <= 4 }
        }
        XCTAssertGreaterThanOrEqual(Double(matches) / Double(count), fraction, "Expected visible RGB \(rgb)")
    }

    private func attach(_ screenshot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
