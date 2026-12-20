//
//  ThemeManager.swift
//  BookVault
//
//  Created by Claude Code on 12/29/25.
//

import SwiftUI

// MARK: - AppTheme

enum AppTheme: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

// MARK: - AppPalette

enum AppPalette: String, CaseIterable {
    case classic
    case forest
    case plum
    case copper

    var name: String {
        switch self {
        case .classic: "Classic Blue"
        case .forest: "Forest"
        case .plum: "Plum"
        case .copper: "Copper"
        }
    }

    var accent: Color {
        switch self {
        case .classic: Color(.classicAccent)
        case .forest: Color(.forestAccent)
        case .plum: Color(.plumAccent)
        case .copper: Color(.copperAccent)
        }
    }

    var gradientEnd: Color {
        switch self {
        case .classic: .purple
        case .forest: .teal
        case .plum: .pink
        case .copper: .yellow
        }
    }

    /// Book covers always have a dark progress track, independent of appearance.
    var artworkProgress: Color {
        Color(uiColor: UIColor(accent).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
    }

    /// White on the deeper light-mode fill, black on the lighter dark-mode fill.
    static let onAccent = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
}

extension EnvironmentValues {
    @Entry var bookPalette: AppPalette = .classic
}

// MARK: - ThemeManager

/// Manages app theme preferences
@MainActor
class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    // MARK: - Constants

    static let themeKey = "selectedTheme"
    static let paletteKey = "selectedPalette"

    // MARK: - Properties

    private let userDefaults: UserDefaults

    @Published var selectedTheme: AppTheme {
        didSet {
            userDefaults.set(selectedTheme.rawValue, forKey: ThemeManager.themeKey)
        }
    }

    @Published var selectedPalette: AppPalette {
        didSet { userDefaults.set(selectedPalette.rawValue, forKey: ThemeManager.paletteKey) }
    }

    // MARK: - Initialization

    /// Production singleton initializer using standard UserDefaults
    private convenience init() {
        self.init(userDefaults: .standard)
    }

    /// Testable initializer that accepts a UserDefaults instance
    /// - Parameter userDefaults: The UserDefaults store to use for persistence
    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
        // Load saved theme or default to system
        let savedTheme = userDefaults.string(forKey: ThemeManager.themeKey)
        self.selectedTheme = AppTheme(rawValue: savedTheme ?? "") ?? .system
        let savedPalette = userDefaults.string(forKey: ThemeManager.paletteKey)
        self.selectedPalette = AppPalette(rawValue: savedPalette ?? "") ?? .classic
    }
}
