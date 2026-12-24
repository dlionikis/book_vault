//
//  MiniPlayerInset.swift
//  BookVault
//
//  Reserves space for the mini player at the bottom of a screen's content.
//

import SwiftUI

// MARK: - MiniPlayerInset

/// On older systems the inset belongs inside each navigation destination so its
/// scroll view can reserve space above the tab bar.
private struct MiniPlayerInset: ViewModifier {
    @ObservedObject private var audioPlayer = AudioPlayerManager.shared

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if audioPlayer.currentBook != nil {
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
        if #available(iOS 26.1, *) {
            self
        } else {
            modifier(MiniPlayerInset())
        }
    }

    @ViewBuilder
    func miniPlayerTabAccessory(isLoaded: Bool) -> some View {
        if #available(iOS 26.1, *) {
            // The conditional accessory overload preserves the TabView's identity
            // when the first book loads, and reserves no space before then.
            tabViewBottomAccessory(isEnabled: isLoaded) {
                MiniPlayerAccessory()
            }
        } else {
            self
        }
    }
}
