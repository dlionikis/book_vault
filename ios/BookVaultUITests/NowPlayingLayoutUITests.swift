//
//  NowPlayingLayoutUITests.swift
//  BookVaultUITests
//
//  Layout checks for the full player, rendered against mock data.
//

import XCTest

/// Renders `NowPlayingView` via the harness (no backend, no session, no audio)
/// and asserts the vertical arrangement.
///
/// Does not subclass `UITestCase`: that launches the app into the normal login
/// flow, and this needs the harness launch argument instead.
final class NowPlayingLayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--harness-now-playing"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
        try super.tearDownWithError()
    }

    func testPlayerAccessibilityAudit() throws {
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
        try app.performAccessibilityAudit(for: [.elementDetection, .trait, .sufficientElementDescription])
    }

    func testTransportAndOptionsHaveNamedTapTargets() {
        // XCTest can return 43.99999999999999 for a 44-point SwiftUI frame.
        let minimum = CGFloat(44) - 0.001
        for name in ["Previous Chapter", "Skip backward 30 seconds", "Play", "Skip forward 30 seconds", "Next Chapter",
                     "The Last Cartographer", "Sleep timer, off", "Playback speed, 1×"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.isHittable, name)
            XCTAssertGreaterThanOrEqual(button.frame.width, minimum, name)
            XCTAssertGreaterThanOrEqual(button.frame.height, minimum, name)
        }
        let chapter = app.buttons["Chapter 2: The Beginning of the End"]
        XCTAssertGreaterThanOrEqual(chapter.frame.height, minimum)
    }

    func testLargestTextKeepsChapterAndSpeedSheetReachable() {
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let title = app.staticTexts["Chapter 2: The Beginning of the End"]
        XCTAssertGreaterThan(title.frame.width, 250)
        XCTAssertGreaterThan(title.frame.height, 60)
        verifySpeedSelection()
    }

    func testLandscapeKeepsSpeedSheetReachable() {
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        verifySpeedSelection()
    }

    private func verifySpeedSelection() {
        let speed = app.buttons["Playback speed, 1×"]
        reveal(speed)
        speed.tap()
        let preset = app.buttons["1.25×"]
        reveal(preset)
        preset.tap()
        let apply = app.buttons["Apply"]
        reveal(apply)
        apply.tap()
        XCTAssertTrue(app.buttons["Playback speed, 1.25×"].waitForExistence(timeout: 5))
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0 ..< 5 {
            if element.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, element.debugDescription)
    }

    func testRTLTimelineMatchesItsPhysicalTimeDirection() {
        app.terminate()
        app.launchArguments += ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]
        app.launch()
        let speed = app.buttons["Playback speed, 1×"]
        XCTAssertLessThan(speed.frame.midX, app.buttons["Sleep timer, off"].frame.midX)
        XCTAssertLessThan(app.staticTexts["3:13"].frame.midX, app.staticTexts["30:05"].frame.midX)
        XCTAssertLessThan(app.buttons["Previous Chapter"].frame.midX, app.buttons["Next Chapter"].frame.midX)
        let timeline = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Chapter position'")).firstMatch
        timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label MATCHES '7:[23][0-9]'")).firstMatch.exists)
    }

    /// Attaches a screenshot so the layout can be eyeballed from the test
    /// results bundle.
    func testCaptureLayout() throws {
        XCTAssertTrue(
            app.staticTexts["Chapter 2: The Beginning of the End"].waitForExistence(timeout: 20),
            "Expected the harness to render the player"
        )

        let shot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        shot.name = "now-playing-layout"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testChapterTimelineExposesPositionAndSupportsScrubbing() {
        let timeline = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", "Chapter position")
        ).firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 8))
        XCTAssertEqual(timeline.value as? String, "3 minutes, 13 seconds of 30 minutes, 5 seconds")
        XCTAssertGreaterThanOrEqual(timeline.frame.height, 44)

        // A quarter of chapter two is 7:31 into the chapter. Applying that as a
        // book timestamp would jump back to chapter one.
        timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.12)).tap()
        XCTAssertTrue(app.staticTexts["Chapter 2: The Beginning of the End"].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "7:[23][0-9]")).firstMatch.waitForExistence(timeout: 3))
    }

    func testBookTimelineExposesPositionAndSupportsDragging() {
        app.terminate()
        app.launchArguments += ["--without-chapters", "--harness-playing"]
        app.launch()

        let timeline = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", "Book position")
        ).firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 8))
        XCTAssertEqual(timeline.value as? String, "33 minutes, 20 seconds of 8 hours, 12 minutes")
        XCTAssertGreaterThanOrEqual(timeline.frame.height, 44)
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        let end = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.2, thenDragTo: end)
        let halfway = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "4:0[56]:[0-5][0-9]"))
        XCTAssertTrue(halfway.firstMatch.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Pause"].isHittable)
        XCTAssertFalse(app.buttons["Next Chapter"].exists)
        app.buttons["Sleep timer, off"].tap()
        let endOfChapter = app.buttons["End of Chapter"]
        XCTAssertTrue(endOfChapter.waitForExistence(timeout: 5))
        XCTAssertFalse(endOfChapter.isEnabled)
        let footer = app.staticTexts["This book has no chapter information."]
        for _ in 0 ..< 3 where !footer.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(footer.isHittable)
        let sheet = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        sheet.name = "chapterless-disabled-sleep-option"
        sheet.lifetime = .keepAlways
        add(sheet)
    }

    /// The controls block should sit against the bottom of the sheet rather
    /// than directly under the title, which is what leaves a visible gap.
    func testControlsAreAnchoredToTheBottom() throws {
        XCTAssertTrue(
            app.staticTexts["Chapter 2: The Beginning of the End"].waitForExistence(timeout: 20),
            "Expected the harness to render the player"
        )

        let window = app.windows.firstMatch.frame
        let sleepButton = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Sleep timer"))
            .firstMatch
        XCTAssertTrue(sleepButton.waitForExistence(timeout: 5), "Expected the sleep button")

        // The gap below the last control, as a fraction of the window. The old
        // fixed-percentage layout left ~17% here; anything that large reads as
        // the sheet being unfinished.
        let gapBelow = window.maxY - sleepButton.frame.maxY
        XCTAssertLessThan(
            gapBelow / window.height,
            0.12,
            "Controls should be anchored near the bottom; gap was \(gapBelow)pt of \(window.height)pt"
        )
    }

    /// The gap between the two blocks is intentional breathing room, but it
    /// shouldn't grow back into the empty band the fixed-percentage layout left.
    func testGapBetweenBlocksStaysModest() throws {
        let author = app.staticTexts["Marina Solano"]
        XCTAssertTrue(author.waitForExistence(timeout: 20), "Expected the author label")

        let chapterRow = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Chapter 2:"))
            .firstMatch
        XCTAssertTrue(chapterRow.waitForExistence(timeout: 5), "Expected the chapter row")

        let window = app.windows.firstMatch.frame
        let gap = chapterRow.frame.minY - author.frame.maxY
        XCTAssertLessThan(
            gap / window.height,
            0.15,
            "Mid-screen gap should stay modest; was \(gap)pt of \(window.height)pt"
        )
    }

    /// The slack should collect between the title and the chapter row, so the
    /// two blocks read as top- and bottom-anchored groups.
    func testSlackSitsAboveTheChapterRow() throws {
        let chapterRow = app.staticTexts["Chapter 2: The Beginning of the End"]
        XCTAssertTrue(chapterRow.waitForExistence(timeout: 20), "Expected the chapter row")

        let author = app.staticTexts["Marina Solano"]
        XCTAssertTrue(author.waitForExistence(timeout: 5), "Expected the author label")

        XCTAssertGreaterThan(
            chapterRow.frame.minY - author.frame.maxY,
            0,
            "Chapter row should sit below the author label"
        )
    }
}
