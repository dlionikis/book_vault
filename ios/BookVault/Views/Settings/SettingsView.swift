//
//  SettingsView.swift
//  BookVault
//
//  Created by Claude Code on 12/29/25.
//

import SwiftUI

/// Settings screen with user preferences and account management
struct SettingsView: View {
    @EnvironmentObject var authManager: AuthManager
    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var appIconManager = AppIconManager.shared
    @ObservedObject private var biometricManager = BiometricAuthManager.shared
    @ObservedObject private var playbackSettings = PlaybackSettings.shared
    @State private var showingLogoutConfirmation = false
    @State private var showingDisableBiometricConfirmation = false
    @State private var showingClearCacheConfirmation = false
    @State private var showingPlaybackSpeedPicker = false
    @State private var isLoggingOut = false

    // Cache statistics
    @State private var coverCacheStats: CoverCacheManager.CoverCacheStats?
    @State private var libraryCacheStats: LibraryCacheManager.LibraryCacheStats?
    @State private var downloadedBooksCount: Int = 0
    @State private var downloadedBooksSize: Int64 = 0

    var body: some View {
        NavigationStack {
            List {
                // Appearance Section
                Section {
                    Picker("Appearance", selection: $themeManager.selectedTheme) {
                        ForEach(AppTheme.allCases, id: \.self) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Color Palette", selection: $themeManager.selectedPalette) {
                        ForEach(AppPalette.allCases, id: \.self) { palette in
                            Text(palette.name).tag(palette)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("Color Palette")
                    .accessibilityValue(themeManager.selectedPalette.name)
                    .accessibilityIdentifier(A11y.Settings.colorPalette)

                    if appIconManager.supportsAlternateIcons {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("App Icon")
                                .font(.subheadline)
                                .foregroundStyle(PaletteColor.secondaryText)

                            HStack(spacing: 0) {
                                ForEach(AppIconColor.allCases) { iconColor in
                                    Button {
                                        appIconManager.selectedIcon = iconColor
                                    } label: {
                                        Image("IconPreview-\(iconColor.rawValue)")
                                            .resizable()
                                            .scaledToFit()
                                            .frame(maxWidth: 32, maxHeight: 32)
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                            .overlay(alignment: .bottomTrailing) {
                                                if appIconManager.selectedIcon == iconColor {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .symbolRenderingMode(.palette)
                                                        .foregroundStyle(.white, .black)
                                                        .font(.system(size: 14, weight: .bold))
                                                }
                                            }
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(iconColor.rawValue) icon")
                                    .accessibilityAddTraits(
                                        appIconManager.selectedIcon == iconColor ? .isSelected : []
                                    )
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Choose your appearance, color palette, and app icon.")
                }
                .paletteListRow()

                // Playback Section
                Section {
                    Button {
                        showingPlaybackSpeedPicker = true
                    } label: {
                        HStack {
                            Text("Default Speed")
                                .foregroundStyle(PaletteColor.primaryText)
                            Spacer()
                            Text(String(format: "%.2fx", playbackSettings.defaultPlaybackRate))
                                .foregroundStyle(PaletteColor.secondaryText)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(PaletteColor.secondaryText)
                        }
                    }
                    .accessibilityIdentifier(A11y.Settings.defaultSpeed)
                } header: {
                    Text("Playback")
                } footer: {
                    Text("New audiobooks will start at this speed")
                }
                .paletteListRow()

                // Security Section
                if biometricManager.canUseBiometrics {
                    Section {
                        Toggle(
                            "\(biometricManager.biometryName) Login",
                            isOn: Binding(
                                get: { biometricManager.isBiometricEnabled },
                                set: { newValue in
                                    if !newValue {
                                        showingDisableBiometricConfirmation = true
                                    }
                                    // Enable is handled via login flow, not here
                                }
                            )
                        )
                        .disabled(!biometricManager.isBiometricEnabled)

                        if !biometricManager.isBiometricEnabled {
                            Text("Log in with your password to enable \(biometricManager.biometryName)")
                                .font(.caption)
                                .foregroundStyle(PaletteColor.secondaryText)
                        }
                    } header: {
                        Text("Security")
                    }
                    .paletteListRow()
                }

                // Account Section
                Section {
                    if let username = authManager.username {
                        HStack {
                            Text("Username")
                                .foregroundStyle(PaletteColor.secondaryText)
                            Spacer()
                            Text(username)
                        }
                    }

                    Button(role: .destructive) {
                        showingLogoutConfirmation = true
                    } label: {
                        HStack {
                            if isLoggingOut {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle())
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                            }
                            Text("Log Out")
                        }
                    }
                    .disabled(isLoggingOut)
                } header: {
                    Text("Account")
                }
                .paletteListRow()

                // About Section
                Section {
                    HStack {
                        Text("Version")
                            .foregroundStyle(PaletteColor.secondaryText)
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundStyle(PaletteColor.secondaryText)
                    }
                } header: {
                    Text("About")
                }
                .paletteListRow()

                // Storage Section
                Section {
                    // Cover images cache
                    if let stats = coverCacheStats {
                        DisclosureGroup {
                            if let cachedAt = stats.newestCachedAt {
                                HStack {
                                    Text("Last Cached")
                                    Spacer()
                                    Text(cachedAt, style: .relative)
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                            if let accessed = stats.lastAccessedAt {
                                HStack {
                                    Text("Last Accessed")
                                    Spacer()
                                    Text(accessed, style: .relative)
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                            HStack {
                                Text("Total Accesses")
                                Spacer()
                                Text("\(stats.totalAccessCount)")
                                    .foregroundStyle(PaletteColor.secondaryText)
                            }
                        } label: {
                            HStack {
                                Label("Cover Images", systemImage: "photo.stack")
                                Spacer()
                                Text("\(stats.count) (\(formatBytes(stats.totalSize)))")
                                    .foregroundStyle(PaletteColor.secondaryText)
                            }
                        }
                    }

                    // Library cache
                    if let stats = libraryCacheStats {
                        DisclosureGroup {
                            if let createdAt = stats.createdAt {
                                HStack {
                                    Text("Created")
                                    Spacer()
                                    Text(createdAt, style: .relative)
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                            if let syncDate = stats.lastSyncDate {
                                HStack {
                                    Text("Last Synced")
                                    Spacer()
                                    Text(syncDate, style: .relative)
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                            if let accessed = stats.lastAccessedAt {
                                HStack {
                                    Text("Last Accessed")
                                    Spacer()
                                    Text(accessed, style: .relative)
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                            HStack {
                                Text("Access Count")
                                Spacer()
                                Text("\(stats.accessCount)")
                                    .foregroundStyle(PaletteColor.secondaryText)
                            }
                        } label: {
                            HStack {
                                Label("Library Cache", systemImage: "books.vertical")
                                Spacer()
                                if stats.bookCount > 0 {
                                    Text("\(stats.bookCount) books")
                                        .foregroundStyle(PaletteColor.secondaryText)
                                } else {
                                    Text("Empty")
                                        .foregroundStyle(PaletteColor.secondaryText)
                                }
                            }
                        }
                    }

                    // Downloaded audiobooks
                    HStack {
                        Label("Downloaded Books", systemImage: "arrow.down.circle.fill")
                        Spacer()
                        Text("\(downloadedBooksCount) books (\(formatBytes(downloadedBooksSize)))")
                            .foregroundStyle(PaletteColor.secondaryText)
                    }

                    // Clear cache button
                    Button(role: .destructive) {
                        showingClearCacheConfirmation = true
                    } label: {
                        Label("Clear Cover Cache", systemImage: "trash")
                    }
                } header: {
                    Text("Storage")
                } footer: {
                    Text("Cover images are cached locally for faster loading. Access counts show cache usage.")
                }
                .paletteListRow()
            }
            .onAppear {
                refreshCacheStats()
            }
            .miniPlayerInset()
            .paletteScreen()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .confirmationDialog("Log Out", isPresented: $showingLogoutConfirmation) {
                Button("Log Out", role: .destructive) {
                    Task {
                        isLoggingOut = true
                        await authManager.logout()
                        isLoggingOut = false
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Are you sure you want to log out?")
            }
            .confirmationDialog(
                "Disable \(biometricManager.biometryName)?",
                isPresented: $showingDisableBiometricConfirmation
            ) {
                Button("Disable", role: .destructive) {
                    biometricManager.disableBiometric()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You'll need to enter your password to log in")
            }
            .confirmationDialog(
                "Clear Cover Cache?",
                isPresented: $showingClearCacheConfirmation
            ) {
                Button("Clear Cache", role: .destructive) {
                    CoverCacheManager.shared.clearCache()
                    refreshCacheStats()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let stats = coverCacheStats {
                    Text("This will remove \(stats.count) cached cover images (\(formatBytes(stats.totalSize))). They will be re-downloaded as needed.")
                } else {
                    Text("This will clear all cached cover images.")
                }
            }
            .sheet(isPresented: $showingPlaybackSpeedPicker) {
                PlaybackSpeedPicker(
                    currentRate: playbackSettings.defaultPlaybackRate
                ) { selectedRate in
                    playbackSettings.defaultPlaybackRate = selectedRate
                    showingPlaybackSpeedPicker = false
                }
            }
        }
    }

    // MARK: - Private Methods

    private func refreshCacheStats() {
        // Cover cache stats
        coverCacheStats = CoverCacheManager.shared.getCacheStats()

        // Library cache stats (use getCacheStats to avoid incrementing access count)
        libraryCacheStats = LibraryCacheManager.shared.getCacheStats()

        // Downloaded books stats
        let downloadStats = DownloadManager.shared.getStorageStats()
        downloadedBooksCount = downloadStats.count
        downloadedBooksSize = downloadStats.size
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Previews

#Preview("Settings") {
    SettingsView()
        .environmentObject(AuthManager.shared)
}

#Preview("Settings (Dark)") {
    SettingsView()
        .environmentObject(AuthManager.shared)
        .preferredColorScheme(.dark)
}
