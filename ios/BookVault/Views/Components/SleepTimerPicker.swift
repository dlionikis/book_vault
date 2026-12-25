//
//  SleepTimerPicker.swift
//  BookVault
//
//  Sheet for arming, extending, and cancelling the sleep timer.
//  Mirrors PlaybackSpeedPicker's structure and presentation.
//

import Combine
import SwiftUI

struct SleepTimerPicker: View {
    @Environment(\.bookPalette) private var palette
    let currentState: SleepTimerState
    let hasChapters: Bool
    let lastUsedDuration: TimeInterval
    let currentTime: TimeInterval
    let onSelectDuration: (TimeInterval) -> Void
    /// The chapter boundary is resolved by the caller, which owns the player.
    let onSelectEndOfChapter: () -> Void
    let onCancel: () -> Void
    let onExtend: () -> Void

    /// Drives the countdown readout at the top of the sheet.
    @State private var tick = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var isArmed: Bool {
        if case .off = currentState { return false }
        return true
    }

    private var activeMode: SleepTimerMode? {
        switch currentState {
        case .off: nil
        case let .armed(mode, _), let .fading(mode, _): mode
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isArmed {
                    armedHeader
                }

                List {
                    // Turn-off sits above the presets, not below them. Killing a
                    // running timer is the most likely reason to reopen this
                    // sheet, and with the armed header taking the top third,
                    // anything after the preset list falls below the fold.
                    if isArmed {
                        Section {
                            Button(role: .destructive) {
                                onCancel()
                            } label: {
                                Label("Turn Off Sleep Timer", systemImage: "moon.slash")
                            }
                        }
                        .paletteListRow()
                    }

                    Section {
                        ForEach(SleepTimerManager.presets, id: \.self) { preset in
                            presetRow(preset)
                        }
                    } header: {
                        Text(isArmed ? "Change To" : "Pause After")
                    }
                    .paletteListRow()

                    Section {
                        endOfChapterRow
                    } footer: {
                        if !hasChapters {
                            Text("This book has no chapter information.")
                        }
                    }
                    .paletteListRow()
                }
                .listStyle(.insetGrouped)
            }
            .paletteScreen()
            .navigationTitle("Sleep Timer")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onReceive(ticker) { tick = $0 }
    }

    // MARK: - Subviews

    private var armedHeader: some View {
        VStack(spacing: 12) {
            Text(
                SleepTimerManager.countdownText(
                    for: currentState,
                    now: tick,
                    currentTime: currentTime
                ) ?? "--:--"
            )
            .font(.system(size: 44, weight: .bold, design: .rounded))
            .monospacedDigit()
            .accessibilityLabel(SleepTimerManager.accessibilityLabel(for: currentState, now: tick))

            Text("until playback pauses")
                .accessibilityHidden(true)
                .font(.subheadline)
                .foregroundStyle(PaletteColor.secondaryText)

            Button {
                onExtend()
            } label: {
                Label("Add 15 Minutes", systemImage: "plus.circle")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(palette.accent.opacity(0.15))
                    .cornerRadius(8)
            }
            .foregroundStyle(PaletteColor.primaryText)
        }
        .padding(.top, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private func presetRow(_ preset: TimeInterval) -> some View {
        Button {
            onSelectDuration(preset)
        } label: {
            HStack {
                Text(label(for: preset))
                    .foregroundStyle(PaletteColor.primaryText)
                Spacer()
                if isSelected(preset) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(palette.accent)
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var endOfChapterRow: some View {
        Button {
            onSelectEndOfChapter()
        } label: {
            HStack {
                Label("End of Chapter", systemImage: "book.closed")
                    .foregroundStyle(hasChapters ? .primary : .secondary)
                Spacer()
                if isEndOfChapterActive {
                    Image(systemName: "checkmark")
                        .foregroundStyle(palette.accent)
                        .fontWeight(.semibold)
                }
            }
        }
        .disabled(!hasChapters)
    }

    private var isEndOfChapterActive: Bool {
        if case .endOfChapter? = activeMode { return true }
        return false
    }

    // MARK: - Helpers

    /// Checked when armed to that duration; otherwise the remembered choice is
    /// shown so the sheet opens with a sensible default highlighted.
    private func isSelected(_ preset: TimeInterval) -> Bool {
        if case let .duration(active)? = activeMode {
            return active == preset
        }
        return !isArmed && preset == lastUsedDuration
    }

    private func label(for preset: TimeInterval) -> String {
        let unit: Duration.UnitsFormatStyle.Unit = preset.truncatingRemainder(dividingBy: 3600) == 0 ? .hours : .minutes
        return Duration.seconds(preset).formatted(.units(allowed: [unit], width: .wide))
    }
}

// MARK: - Previews

#Preview("Sleep Timer - Off") {
    SleepTimerPicker(
        currentState: .off,
        hasChapters: true,
        lastUsedDuration: 30 * 60,
        currentTime: 0,
        onSelectDuration: { _ in },
        onSelectEndOfChapter: {},
        onCancel: {},
        onExtend: {}
    )
}

#Preview("Sleep Timer - Armed") {
    SleepTimerPicker(
        currentState: .armed(
            mode: .duration(15 * 60),
            fireDate: Date().addingTimeInterval(12 * 60 + 45)
        ),
        hasChapters: true,
        lastUsedDuration: 15 * 60,
        currentTime: 0,
        onSelectDuration: { _ in },
        onSelectEndOfChapter: {},
        onCancel: {},
        onExtend: {}
    )
}

#Preview("Sleep Timer - No Chapters") {
    SleepTimerPicker(
        currentState: .off,
        hasChapters: false,
        lastUsedDuration: 30 * 60,
        currentTime: 0,
        onSelectDuration: { _ in },
        onSelectEndOfChapter: {},
        onCancel: {},
        onExtend: {}
    )
}
