//
//  OfflineModeView.swift
//  BookVault
//
//  Created by Claude Code on 12/29/25.
//  Phase 8: Offline Mode Support
//

import SwiftUI

// MARK: - OfflineModeView

/// Informational view shown in the "Offline" tab when device is offline
/// Explains what features are available and unavailable
struct OfflineModeView: View {
    @ObservedObject private var networkMonitor = NetworkMonitor.shared
    @Binding var selectedTab: Tab

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                // Offline icon
                Image(systemName: "wifi.slash")
                    .font(.system(size: 70))
                    .foregroundColor(.orange)

                // Title
                Text("You're Offline")
                    .font(.title)
                    .fontWeight(.bold)

                // Description
                Text("Catalog, Browse, Search, and Restores require an internet connection.")
                    .font(.body)
                    .foregroundStyle(PaletteColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                // Available features card
                VStack(alignment: .leading, spacing: 16) {
                    Text("Available Offline")
                        .font(.headline)
                        .foregroundStyle(PaletteColor.primaryText)

                    VStack(alignment: .leading, spacing: 12) {
                        OfflineFeatureRow(
                            icon: "books.vertical",
                            title: "Your Library",
                            description: "Browse your cached library books"
                        )

                        OfflineFeatureRow(
                            icon: "arrow.down.circle.fill",
                            title: "Downloads",
                            description: "Play downloaded audiobooks"
                        )

                        OfflineFeatureRow(
                            icon: "clock",
                            title: "Playback Progress",
                            description: "Syncs when you're back online"
                        )
                    }
                }
                .padding(20)
                .background(PaletteColor.surface)
                .cornerRadius(12)
                .padding(.horizontal, 24)

                // Action buttons
                VStack(spacing: 12) {
                    // Retry connection button - refreshes network status and switches tab if connected
                    Button {
                        Task {
                            await retryConnection()
                        }
                    } label: {
                        HStack {
                            Image(systemName: "arrow.clockwise")
                            Text("Retry Connection")
                        }
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal, 24)

                    Button {
                        selectedTab = .library
                    } label: {
                        HStack {
                            Image(systemName: "books.vertical")
                            Text("Go to Library")
                        }
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal, 24)

                    Button {
                        selectedTab = .downloads
                    } label: {
                        HStack {
                            Image(systemName: "arrow.down.circle")
                            Text("Go to Downloads")
                        }
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal, 24)
                }

                Spacer()

                // Connection status with live indicator
                HStack(spacing: 8) {
                    Circle()
                        .fill(networkMonitor.isConnected ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(networkMonitor.isConnected ? "Connected - Tap Retry" : "No Connection")
                        .font(.caption)
                        .foregroundColor(networkMonitor.isConnected ? .green : .secondary)
                }
                .padding(.bottom, 20)
                .animation(.easeInOut, value: networkMonitor.isConnected)
            }
            .miniPlayerInset()
            .paletteScreen()
            .navigationTitle("Offline Mode")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// Retry connection with multiple attempts
    /// WiFi can take a moment to reconnect after being re-enabled
    private func retryConnection() async {
        DebugLogger.network("Retry button tapped - starting connection check")

        // First, restart the monitor to ensure fresh state
        networkMonitor.restartMonitor()
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds for monitor to initialize

        // Try up to 3 times with delays to allow WiFi to fully reconnect
        for attempt in 1 ... 3 {
            DebugLogger.network("Attempt \(attempt): refreshing network status")
            networkMonitor.refreshStatus()

            // Small delay to let the status update propagate
            try? await Task.sleep(nanoseconds: 300_000_000) // 0.3 seconds

            if networkMonitor.isConnected {
                DebugLogger.network("Connected on attempt \(attempt)! Switching to Catalog tab")
                if AuthManager.shared.isOfflineMode {
                    await AuthManager.shared.promoteToOnlineIfPossible()
                }
                if !AuthManager.shared.isOfflineMode {
                    selectedTab = .catalog
                }
                return
            }

            if attempt < 3 {
                DebugLogger.network("Not connected yet, waiting before retry...")
                try? await Task.sleep(nanoseconds: 700_000_000) // 0.7 seconds
            }
        }

        DebugLogger.network("Still offline after 3 attempts")
    }
}

// MARK: - OfflineFeatureRow

/// Row component for showing available offline features
struct OfflineFeatureRow: View {
    @Environment(\.bookPalette) private var palette
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(palette.accent)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(PaletteColor.secondaryText)
            }
        }
    }
}

// MARK: - Preview

#Preview("Offline Mode") {
    struct PreviewWrapper: View {
        @State private var tab: Tab = .offline

        var body: some View {
            OfflineModeView(selectedTab: $tab)
        }
    }

    return PreviewWrapper()
}
