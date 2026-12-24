//
//  TabNavigationUITests.swift
//  BookVaultUITests
//
//  U4 from docs/plans/ios-ui-testing-plan.md.
//

import XCTest

/// U4 — the directly visible tabs are reachable and select correctly.
///
/// Two related tests are deferred: reaching the overflow tabs via "More", and
/// switching away and back. Both depend on interactions that currently fail for the
/// same reason as U3 (elements existing but not hittable). See the "Deferred" section
/// of docs/plans/ios-ui-testing-plan.md.
///
/// Requires a running backend: `npm run dev`.
final class TabNavigationUITests: UITestCase {
    /// Tabs iOS shows directly in the bar.
    ///
    /// `ContentView` declares **seven** online tabs, but a `TabView` with more than
    /// five collapses the overflow into a system "More" tab, so Downloads, Restores
    /// and Settings are not directly tappable — only the first four plus "More" are
    /// visible. The Offline tab is excluded too: it only appears without connectivity,
    /// which this suite cannot toggle.
    private var directlyVisibleTabs: [(id: String, title: String)] {
        [
            (A11yID.Tab.catalog, "Catalog"),
            (A11yID.Tab.browse, "Browse"),
            (A11yID.Tab.search, "Search"),
            (A11yID.Tab.library, "Library")
        ]
    }

    func testDirectlyVisibleTabsAreReachable() {
        logIn()

        for tab in directlyVisibleTabs {
            let button = require(app.buttons[tab.id], "the \(tab.title) tab button")
            button.tap()
            XCTAssertTrue(
                button.isSelected,
                "Expected the \(tab.title) tab to be selected after tapping it"
            )
        }
    }

    /// The overflow tabs live behind the system "More" tab. Worth asserting because it
    /// is easy to forget three screens are a tap further away than the rest.
    func testOverflowTabsAreReachableViaMore() throws {
        logIn()

        let more = app.tabBars.buttons["More"]
        guard more.waitForExistence(timeout: UITestCase.defaultTimeout) else {
            throw XCTSkip(
                """
                No "More" tab found. If the tab count dropped to five or fewer, the overflow \
                no longer exists and this test should be replaced by direct assertions.
                """
            )
        }
        more.tap()

        // The More screen renders rows as cells; query by label across types rather
        // than assuming staticTexts.
        for title in ["Downloads", "Restores", "Settings"] {
            let row = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", title))
                .firstMatch
            require(row, "\(title) in the More tab list")
        }
    }

    /// Returning to a tab must not leave it blank — a regression mode when tab content
    /// is rebuilt with a new view identity.
    func testSwitchingAwayAndBackRestoresTabContent() throws {
        logIn()
        try requireSeededCatalog()

        // Assert on observable content rather than isSelected: that property proved
        // unreliable in this app (it reads false even for tabs that tap successfully).
        app.buttons[A11yID.Tab.browse].tap()
        require(app.buttons[A11yID.Tab.catalog], "the tab bar after switching to Browse")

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

    func testOfflineLayoutKeepsPlayerAboveTabs() {
        checkOfflineLayout()
    }

    func testOfflineLayoutAtAccessibilityTextSize() {
        checkOfflineLayout(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
    }

    private func checkOfflineLayout(arguments: [String] = []) {
        launch(offline: true, arguments: arguments)
        let offline = app.tabBars.buttons["Offline"]
        XCTAssertTrue(offline.waitForExistence(timeout: 10))
        offline.tap()
        let heading = app.staticTexts["You're Offline"]
        let player = app.buttons[A11yID.MiniPlayer.playPause]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertTrue(player.exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "offline-layout"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertFalse(app.navigationBars.firstMatch.exists, "The Offline tab should use its in-content heading")
        XCTAssertLessThanOrEqual(player.frame.maxY, offline.frame.minY)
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
        XCTAssertTrue(app.tabBars.buttons["Offline"].exists)
    }

    func testDisconnectWithRestoresSelectedAndReconnect() {
        launch(offline: false)
        let more = app.tabBars.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        let restores = app.staticTexts["Restores"].firstMatch
        XCTAssertTrue(restores.waitForExistence(timeout: 5))
        restores.tap()
        setConnectivity("offline")
        let offline = app.tabBars.buttons["Offline"]
        XCTAssertTrue(offline.waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.buttons["Restores"].exists)
        XCTAssertTrue(offline.isSelected || app.tabBars.buttons["Library"].isSelected)
        setConnectivity("online")
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        XCTAssertTrue(restores.waitForExistence(timeout: 5))
    }
}
