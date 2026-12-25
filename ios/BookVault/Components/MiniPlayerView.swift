//
//  MiniPlayerView.swift
//  BookVault
//
//  Created by Claude Code on 12/27/25.
//  Phase 3.5: Mini Player UI
//

import SwiftUI

// MARK: - MiniPlayerView

/// Separate buttons let the listener open Now Playing or toggle playback.
struct MiniPlayerView: View {
    enum Layout {
        case inset
        case expanded
        case inline
    }

    @ObservedObject private var audioManager = AudioPlayerManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingFullPlayer = false
    var layout: Layout = .inset

    var body: some View {
        if let book = audioManager.currentBook {
            VStack(spacing: 0) {
                if layout == .inset {
                    Divider()
                }
                HStack(spacing: 8) {
                    Button {
                        showingFullPlayer = true
                    } label: {
                        HStack(spacing: 10) {
                            if layout != .inline {
                                coverArt(for: book)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(book.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                if layout == .inset || (layout == .expanded && !dynamicTypeSize.isAccessibilitySize) {
                                    Text(book.authors.map(\.name).joined(separator: ", "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .contextMenu {
                        Button("Hide Mini Player", systemImage: "eye.slash") {
                            PlaybackSettings.shared.showsMiniPlayer = false
                        }
                    }
                    .accessibilityLabel("Now playing: \(book.title)")
                    .accessibilityHint("Opens the full player")
                    .accessibilityIdentifier(A11y.MiniPlayer.info)

                    Button {
                        audioManager.togglePlayPause()
                    } label: {
                        Image(systemName: audioManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(audioManager.isPlaying ? "Pause" : "Play")
                    .accessibilityIdentifier(A11y.MiniPlayer.playPause)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, layout == .inset ? 16 : 4)
                .padding(.vertical, layout == .inset ? 8 : 0)
            }
            .background {
                if layout == .inset {
                    Rectangle().fill(.bar)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.MiniPlayer.root)
            .transition(barTransition)
            .sheet(isPresented: $showingFullPlayer) {
                NowPlayingView()
                    .presentationDragIndicator(.visible)
            }
        }
    }

    /// Slides up from the bottom edge, or cross-fades under Reduce Motion (A5).
    private var barTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private func coverArt(for book: Book) -> some View {
        CachedCoverImage(bookId: book.id, coverUrl: book.coverUrl)
            .scaledToFill()
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - MiniPlayerPreviewHost

/// Preview the inset layout used on iOS 17 through 26.x.
private struct MiniPlayerPreviewHost<Content: View>: View {
    @ViewBuilder var configure: () -> Content

    var body: some View {
        List(0 ..< 20, id: \.self) { index in
            Text("Row \(index)")
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MiniPlayerView()
        }
        .overlay { configure().frame(width: 0, height: 0) }
    }
}

#Preview("Playing") {
    MiniPlayerPreviewHost {
        Color.clear.onAppear {
            AudioPlayerManager.shared.play(book: .mockStandard)
        }
    }
}

#Preview("Paused") {
    MiniPlayerPreviewHost {
        Color.clear.onAppear {
            let manager = AudioPlayerManager.shared
            manager.play(book: .mockStandard)
            manager.pause()
        }
    }
}

#Preview("Long Title") {
    MiniPlayerPreviewHost {
        Color.clear.onAppear {
            AudioPlayerManager.shared.play(book: .mockLongTitle)
        }
    }
}

#Preview("Dark Mode") {
    MiniPlayerPreviewHost {
        Color.clear.onAppear {
            AudioPlayerManager.shared.play(book: .mockStandard)
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Accessibility XL") {
    MiniPlayerPreviewHost {
        Color.clear.onAppear {
            AudioPlayerManager.shared.play(book: .mockLongTitle)
        }
    }
    .environment(\.sizeCategory, .accessibilityExtraLarge)
}
