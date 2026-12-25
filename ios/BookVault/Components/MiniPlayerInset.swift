//
//  MiniPlayerInset.swift
//  BookVault
//
//  Reserves space for the mini player at the bottom of a screen's content.
//

import SwiftUI

extension EnvironmentValues {
    @Entry fileprivate var showsLegacyMiniPlayer = false
}

// MARK: - MiniPlayerInset

/// On older systems the inset belongs inside each navigation destination so its
/// scroll view can reserve space above the tab bar.
private struct MiniPlayerInset: ViewModifier {
    @Environment(\.showsLegacyMiniPlayer) private var showsMiniPlayer

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if showsMiniPlayer {
                MiniPlayerView()
            }
        }
    }
}

// MARK: - MiniPlayerAccessory

@available(iOS 26.1, *)
private struct MiniPlayerAccessory: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        MiniPlayerView(layout: placement == .inline ? .inline : .expanded)
    }
}

extension View {
    @ViewBuilder
    func miniPlayerInset() -> some View {
        // On iOS 26.2 the native accessory swallows the title’s context-menu gesture.
        if #available(iOS 27.0, *) {
            self
        } else {
            modifier(MiniPlayerInset())
        }
    }

    @ViewBuilder
    func miniPlayerTabAccessory(isVisible: Bool) -> some View {
        if #available(iOS 27.0, *) {
            // The conditional accessory overload preserves the TabView's identity
            // when the first book loads, and reserves no space before then.
            tabViewBottomAccessory(isEnabled: isVisible) {
                MiniPlayerAccessory()
            }
        } else {
            environment(\.showsLegacyMiniPlayer, isVisible)
        }
    }
}
