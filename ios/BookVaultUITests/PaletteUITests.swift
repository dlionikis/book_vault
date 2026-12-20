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
        attach(app.screenshot(), "copper-offline-settings")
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
        attach(app.screenshot(), "forest-Dark-library")
        book.tap()
        let play = app.buttons[A11yID.BookDetail.play]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        if !play.isHittable { app.swipeUp() }
        try verifyFill(of: play, expected: [132, 219, 175])
        attach(app.screenshot(), "forest-Dark-book-detail")
    }

    func testCopperBrowseAndSelectedTab() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--harness-library", "-selectedTheme", "Light", "-selectedPalette", "copper"]
        app.launch()
        let browse = app.tabBars.buttons["Browse"]
        XCTAssertTrue(browse.waitForExistence(timeout: 10))
        browse.tap()
        XCTAssertTrue(app.navigationBars["Browse"].waitForExistence(timeout: 10))
        XCTAssertTrue(browse.isSelected)
        attach(app.screenshot(), "copper-Light-browse")
    }

    private func openSettings(in app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.buttons["Offline"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons[A11yID.Settings.colorPalette].waitForExistence(timeout: 5))
    }

    private func selectPalette(_ name: String, in app: XCUIApplication) {
        app.buttons[A11yID.Settings.colorPalette].tap()
        app.buttons[name].tap()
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

    private func attach(_ screenshot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
