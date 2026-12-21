//
//  ChapterListView.swift
//  BookVault
//
//  Created by Claude on 2025-12-28.
//  Phase 5: Chapter Navigation
//

import SwiftUI

// MARK: - ChapterListView

/// Displays a list of chapters for the current audiobook
struct ChapterListView: View {
    // MARK: - Properties

    let chapters: [Chapter]
    let currentChapterId: UUID?
    let onChapterTap: (Chapter) -> Void

    @Environment(\.dismiss) private var dismiss

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Group {
                if chapters.isEmpty {
                    emptyState
                } else {
                    chapterList
                }
            }
            .paletteScreen()
            .navigationTitle("Chapters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray)
                            .imageScale(.large)
                    }
                }
            }
        }
    }

    // MARK: - Subviews

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "list.bullet")
                .font(.system(size: 48))
                .foregroundColor(.gray)

            Text("No Chapters")
                .font(.headline)

            Text("This audiobook doesn't have chapter information")
                .font(.subheadline)
                .foregroundStyle(PaletteColor.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var chapterList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(chapters, id: \.id) { chapter in
                    ChapterRow(
                        chapter: chapter,
                        isCurrentChapter: chapter.id == currentChapterId,
                        onTap: {
                            onChapterTap(chapter)
                        }
                    )
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                    .listRowSeparator(.hidden)
                    .paletteListRow()
                }
            }
            .listStyle(.plain)
            // Open with the current chapter at the top rather than at the
            // start of the book — 40 chapters in, the useful rows are
            // otherwise well off screen.
            //
            // Near the end of the list there isn't enough content left to
            // put the row at the very top; SwiftUI clamps to the maximum
            // offset, which is the wanted "scroll as far as it goes"
            // behaviour, so no special case is needed here.
            //
            // Not animated: this is the sheet's opening state, and animating
            // from the top on every present reads as a glitch.
            .onAppear {
                guard let currentChapterId else { return }
                proxy.scrollTo(currentChapterId, anchor: .top)
            }
        }
    }
}

// MARK: - ChapterRow

private struct ChapterRow: View {
    @Environment(\.bookPalette) private var palette
    let chapter: Chapter
    let isCurrentChapter: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                // Chapter number badge
                VStack {
                    Text("\(chapter.index)")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(isCurrentChapter ? AppPalette.onAccent : .primary)
                        .frame(minWidth: 32)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .background(
                            Capsule()
                                .fill(isCurrentChapter ? palette.accent : Color.gray.opacity(0.2))
                        )
                }

                // Chapter title and playing indicator
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(chapter.title)
                            .font(.subheadline)
                            .fontWeight(isCurrentChapter ? .semibold : .regular)
                            .foregroundColor(isCurrentChapter ? palette.accent : .primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if isCurrentChapter {
                            Image(systemName: "waveform")
                                .font(.caption)
                                .foregroundColor(palette.accent)
                        }
                    }

                    HStack(spacing: 4) {
                        Text("Start:")
                            .font(.caption)
                            .foregroundStyle(PaletteColor.secondaryText)

                        Text(formatTime(chapter.startTime))
                            .font(.caption)
                            .foregroundStyle(PaletteColor.secondaryText)

                        Text("•")
                            .font(.caption)
                            .foregroundStyle(PaletteColor.secondaryText)

                        Text(formatTime(chapter.duration))
                            .font(.caption)
                            .foregroundStyle(PaletteColor.secondaryText)
                    }
                }

                Spacer()

                // Chevron indicator
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.gray.opacity(0.5))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isCurrentChapter ? palette.accent.opacity(0.1) : Color.gray.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isCurrentChapter ? palette.accent.opacity(0.3) : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(
            "\(chapter.title), starts at \(formatTime(chapter.startTime)), duration \(formatTime(chapter.duration))"
        )
        .accessibilityAddTraits(isCurrentChapter ? .isSelected : [])
        .accessibilityHint(isCurrentChapter ? "Currently playing" : "Tap to skip to this chapter")
    }

    // MARK: - Helper Methods

    private func formatTime(_ seconds: Double) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }
}

// MARK: - Previews

#Preview("With Chapters") {
    ChapterListView(
        chapters: Chapter.mockChapters,
        currentChapterId: Chapter.mockChapter2.id,
        onChapterTap: { _ in }
    )
}

#Preview("Empty State") {
    ChapterListView(
        chapters: [],
        currentChapterId: nil,
        onChapterTap: { _ in }
    )
}

#Preview("Single Chapter") {
    ChapterListView(
        chapters: [Chapter.mockChapter1],
        currentChapterId: Chapter.mockChapter1.id,
        onChapterTap: { _ in }
    )
}

/// Long enough that the current chapter starts off screen, so the
/// scroll-to-current behaviour is actually visible here.
#Preview("Many Chapters") {
    // Each repeat is given a fresh id: duplicate ids in the ForEach would make
    // both the row identity and scrollTo's target ambiguous.
    let many: [Chapter] = (0 ..< 4).flatMap { block in
        Chapter.mockChapters.map { chapter in
            var copy = chapter
            copy.id = UUID()
            copy.index = block * Chapter.mockChapters.count + chapter.index
            return copy
        }
    }

    return ChapterListView(
        chapters: many,
        currentChapterId: many[many.count - 4].id,
        onChapterTap: { _ in }
    )
}

#Preview("Dark Mode") {
    ChapterListView(
        chapters: Chapter.mockChapters,
        currentChapterId: Chapter.mockChapter2.id,
        onChapterTap: { _ in }
    )
    .preferredColorScheme(.dark)
}
