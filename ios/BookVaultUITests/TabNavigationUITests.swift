//
//  TabNavigationUITests.swift
//  BookVaultUITests
//
//  U4 from docs/archive/completed-plans/ios-ui-testing-plan.md.
//

import XCTest

/// Exercises Catalog navigation with a seeded backend.
final class TabNavigationUITests: UITestCase {
    func testSwitchingAwayAndBackRestoresTabContent() throws {
        logIn()
        try requireSeededCatalog()

        // Assert on observable content rather than isSelected: that property proved
        // unreliable in this app (it reads false even for tabs that tap successfully).
        app.tabBars.buttons["Downloads"].tap()
        require(app.buttons[A11yID.Tab.catalog], "the tab bar after switching to Downloads")

        app.buttons[A11yID.Tab.catalog].tap()
        require(anyBookCell, "catalog content after returning to the Catalog tab")
    }
}

/// Exercises the real tabs and both sheets with disk-backed metadata and audio.
@MainActor
final class OfflineLibraryUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(offline: Bool, arguments: [String] = []) {
        continueAfterFailure = false
        app.launchArguments = ["--uitesting", "--harness-library"] + arguments
        if offline { app.launchArguments.append("--harness-offline") }
        app.launch()
    }

    private func setConnectivity(_ state: String) {
        let name = CFNotificationName("com.bookvault.uitest.\(state)" as CFString)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, nil, nil, true)
    }

    private func openPlayingBookDetail(disconnect: Bool) {
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10), "Cold launch should open My Library")
        let toggle = app.buttons[A11yID.MiniPlayer.playPause]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let playing = NSPredicate(format: "label == 'Pause'")
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: playing, object: toggle)], timeout: 10) == .completed)
        app.buttons[A11yID.MiniPlayer.info].tap()
        let title = app.buttons["The Last Cartographer"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        if disconnect {
            setConnectivity("offline")
        }
        title.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        let details = app.descendants(matching: .any).matching(identifier: A11yID.BookDetail.root).firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["The Last Cartographer"].firstMatch.exists)
        done.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.label, "Pause", "Local audio should keep playing through the sheet transition")
    }

    func testHideAndRestoreMiniPlayerDuringPlayback() {
        XCUIDevice.shared.orientation = .portrait
        launch(offline: true)
        addTeardownBlock { @MainActor in
            self.app.tabBars.buttons["Settings"].tap()
            let toggle = self.app.switches["Show Mini Player"]
            if toggle.exists, toggle.value as? String == "0" {
                self.tapSwitch(toggle)
            }
        }
        let player = app.buttons[A11yID.MiniPlayer.playPause]
        let info = app.buttons[A11yID.MiniPlayer.info]
        XCTAssertTrue(player.waitForExistence(timeout: 10))
        player.tap()
        let playing = NSPredicate(format: "label == 'Pause'")
        let started = XCTNSPredicateExpectation(predicate: playing, object: player)
        XCTAssertEqual(XCTWaiter.wait(for: [started], timeout: 10), .completed)
        info.press(forDuration: 1)
        app.buttons["Hide Mini Player"].tap()
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: player)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 5), .completed)
        app.tabBars.buttons["Settings"].tap()
        let show = app.switches["Show Mini Player"]
        XCTAssertTrue(show.waitForExistence(timeout: 5))
        XCTAssertEqual(show.value as? String, "0")
        tapSwitch(show)
        XCTAssertEqual(show.value as? String, "1")
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        XCTAssertEqual(info.label, "Now playing: The Last Cartographer")
        XCTAssertEqual(player.label, "Pause")
        player.tap()
        XCTAssertEqual(player.label, "Play")
    }

    private func tapSwitch(_ row: XCUIElement) {
        // SwiftUI can expose both the labeled row and the trailing UISwitch.
        let control = row.switches.firstMatch
        (control.exists ? control : row).tap()
    }

    func testLandscapeMiniPlayerControls() {
        launch(offline: true)
        let device = XCUIDevice.shared
        device.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let info = app.buttons[A11yID.MiniPlayer.info]
        let toggle = app.buttons[A11yID.MiniPlayer.playPause]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        XCTAssertTrue(info.isHittable)
        XCTAssertTrue(toggle.isHittable)
        XCTAssertLessThanOrEqual(info.frame.maxX, toggle.frame.minX)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.width, window.height)
        XCTAssertTrue(window.contains(toggle.frame))
        toggle.tap()
        let started = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [started], timeout: 5), .completed)
        info.tap()
        XCTAssertTrue(app.buttons["The Last Cartographer"].waitForExistence(timeout: 5))
    }

    func testRootTabHeadersMatchCatalog() {
        launch(offline: false)
        var barHeights: [CGFloat] = []
        var pickerFrames: [CGRect] = []
        for name in ["Catalog", "Library", "Downloads", "Settings"] {
            app.tabBars.buttons[name].tap()
            let bar = app.navigationBars[name]
            XCTAssertTrue(bar.waitForExistence(timeout: 5))
            barHeights.append(bar.frame.height)
            let capture = XCTAttachment(screenshot: app.screenshot())
            capture.name = name
            capture.lifetime = .keepAlways
            add(capture)
            if name == "Catalog" || name == "Library" {
                let picker = app.segmentedControls.firstMatch
                pickerFrames.append(picker.frame)
                if name == "Library" {
                    picker.buttons["Series"].tap()
                    XCTAssertTrue(picker.buttons["Series"].isSelected)
                    picker.buttons["Books"].tap()
                    XCTAssertTrue(picker.buttons["Books"].isSelected)
                }
            }
        }
        for height in barHeights.dropFirst() {
            XCTAssertEqual(height, barHeights[0], accuracy: 1)
        }
        XCTAssertEqual(pickerFrames[0].minX, pickerFrames[1].minX, accuracy: 1)
        XCTAssertEqual(pickerFrames[0].width, pickerFrames[1].width, accuracy: 1)
    }

    func testSearchKeyboardKeepsMiniPlayerOutOfTheTypingArea() {
        launch(offline: false)
        let catalog = app.tabBars.buttons["Catalog"]
        XCTAssertTrue(catalog.waitForExistence(timeout: 10))
        catalog.tap()
        let player = app.buttons[A11yID.MiniPlayer.playPause]
        app.buttons["Search catalog"].tap()
        let field = app.textFields["Search audiobooks"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("atlas")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        if #available(iOS 26.1, *), player.exists {
            XCTAssertGreaterThanOrEqual(player.frame.minY, keyboard.frame.minY)
        }
        XCTAssertEqual(field.value as? String, "atlas")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(player.isHittable)
    }

    func testSearchBrowseShortcutsKeepMiniPlayerAboveTabs() throws {
        launch(offline: false)
        let catalog = app.tabBars.buttons["Catalog"]
        XCTAssertTrue(catalog.waitForExistence(timeout: 10))
        catalog.tap()
        app.buttons["Search catalog"].tap()

        let player = app.buttons[A11yID.MiniPlayer.playPause]
        for (title, detailTitle) in [
            ("Authors", "Author"), ("Narrators", "Narrator"), ("Categories", "Category"), ("Recently Added", nil)
        ] {
            let shortcut = app.buttons[title]
            XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
            if !shortcut.isHittable { app.scrollViews.firstMatch.swipeUp() }
            shortcut.tap()

            let destination = app.navigationBars[title]
            XCTAssertTrue(destination.waitForExistence(timeout: 5))
            XCTAssertTrue(player.waitForExistence(timeout: 5), title)
            XCTAssertEqual(app.buttons.matching(identifier: A11yID.MiniPlayer.playPause).count, 1, title)
            XCTAssertTrue(player.isHittable, title)
            XCTAssertLessThanOrEqual(player.frame.maxY, catalog.frame.minY, title)
            let nextLabel = player.label == "Play" ? "Pause" : "Play"
            player.tap()
            let changed = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label == %@", nextLabel),
                object: player
            )
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed, title)
            // Populated browse lists also push an author, narrator, or category detail.
            // The local Library fixture can exercise the list error state without a backend.
            if let detailTitle, app.cells.buttons.firstMatch.exists {
                app.collectionViews.firstMatch.swipeUp()
                let rows = app.cells.buttons.allElementsBoundByIndex
                let row = try XCTUnwrap(rows.last(where: { $0.isHittable }))
                XCTAssertLessThanOrEqual(row.frame.maxY, player.frame.minY, title)
                row.tap()
                let detail = app.navigationBars[detailTitle]
                XCTAssertTrue(detail.waitForExistence(timeout: 5))
                XCTAssertTrue(player.isHittable, detailTitle)
                XCTAssertEqual(player.label, nextLabel)
                detail.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(destination.waitForExistence(timeout: 5))
            }
            destination.buttons.element(boundBy: 0).tap()
        }
    }

    func testOfflineLayoutKeepsPlayerAboveTabs() {
        checkOfflineLayout()
    }

    func testOfflineLayoutAtAccessibilityTextSize() {
        checkOfflineLayout(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
    }

    private func checkOfflineLayout(arguments: [String] = []) {
        launch(offline: true, arguments: arguments)
        let catalog = app.tabBars.buttons["Catalog"]
        XCTAssertTrue(catalog.waitForExistence(timeout: 10))
        catalog.tap()
        let heading = app.staticTexts["You're Offline"]
        let player = app.buttons[A11yID.MiniPlayer.playPause]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertTrue(player.exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "offline-layout"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertFalse(app.navigationBars.firstMatch.exists, "Offline content should use its in-content heading")
        XCTAssertLessThanOrEqual(player.frame.maxY, catalog.frame.minY)
        XCTAssertTrue(player.isHittable)
        player.tap()
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: player)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 10), .completed)

        let content = app.scrollViews.firstMatch
        let downloads = app.buttons["Go to Downloads"]
        for _ in 0 ..< 4 where downloads.frame.maxY > player.frame.minY {
            content.swipeUp()
        }
        XCTAssertTrue(downloads.isHittable)
        XCTAssertLessThanOrEqual(downloads.frame.maxY, player.frame.minY)
        downloads.tap()
        XCTAssertTrue(app.tabBars.buttons["Downloads"].isSelected)
        XCTAssertTrue(app.navigationBars["Downloads"].waitForExistence(timeout: 5))
    }

    func testColdOfflinePlayerOpensCachedDetail() {
        launch(offline: true)
        openPlayingBookDetail(disconnect: false)
        XCTAssertTrue(app.tabBars.buttons["Downloads"].exists)
        XCTAssertFalse(app.tabBars.buttons["Restores"].exists)
        let metadataOnly = app.buttons[A11yID.bookCell("BEEF0000-0000-4000-8000-000000000003")]
        XCTAssertTrue(metadataOnly.waitForExistence(timeout: 5))
        metadataOnly.tap()
        XCTAssertTrue(app.staticTexts["Library Metadata Only"].firstMatch.waitForExistence(timeout: 5))
    }

    func testDisconnectDuringPlaybackOpensCachedDetail() {
        launch(offline: false)
        openPlayingBookDetail(disconnect: true)
        XCTAssertTrue(app.tabBars.buttons["Library"].isSelected)
    }

    func testDisconnectWithRestoresSelectedAndReconnect() {
        launch(offline: false)
        let downloads = app.tabBars.buttons["Downloads"]
        XCTAssertTrue(downloads.waitForExistence(timeout: 10))
        downloads.tap()
        let restores = app.buttons["Restore Requests"]
        XCTAssertTrue(restores.waitForExistence(timeout: 5))
        restores.tap()
        XCTAssertTrue(app.navigationBars["Restore Requests"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[A11yID.MiniPlayer.playPause].isHittable)
        setConnectivity("offline")
        XCTAssertTrue(app.navigationBars["Downloads"].waitForExistence(timeout: 10))
        XCTAssertFalse(restores.exists)
        XCTAssertTrue(downloads.isSelected)
        setConnectivity("online")
        XCTAssertTrue(restores.waitForExistence(timeout: 10))
        XCTAssertTrue(downloads.isSelected)
    }

    func testSearchKeepsQueryAndTabOrderAcrossConnectivityChanges() {
        launch(offline: false)
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Catalog"].waitForExistence(timeout: 10))
        let expected = ["Catalog", "Library", "Downloads", "Settings"]
        XCTAssertEqual(tabs.allElementsBoundByIndex.map(\.label), expected)
        tabs["Catalog"].tap()
        app.buttons["Search catalog"].tap()
        let field = app.textFields["Search audiobooks"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("atlas")
        setConnectivity("offline")
        XCTAssertTrue(app.staticTexts["You're Offline"].waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.allElementsBoundByIndex.map(\.label), expected)
        XCTAssertTrue(tabs["Catalog"].isSelected)
        setConnectivity("online")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "atlas")
        XCTAssertTrue(tabs["Catalog"].isSelected)
    }
}
