# fix(ios): Hide the Restores tab while offline

> **Archived December 23, 2026:** Completed implementation or dated validation record. See the [documentation audit](2026-12-review/documentation-audit-2026-12.md) for current dispositions.

Status: Implemented and validated on the iOS simulator.

## Problem

The Restores tab requires an internet connection but remains visible in offline mode.

## Scope

Only show the Restores tab when the app is online, using the app's existing connectivity/offline-mode behavior. Investigate `ios/BookVault/ContentView.swift` and its existing handling of other online-only tabs.

## Acceptance criteria

- [x] Restores is absent on an offline launch, including authenticated offline mode.
- [x] Restores disappears when connectivity is lost and reappears when the app returns online.
- [x] If Restores is selected when the device goes offline, selection moves to an available tab (such as Library) without a blank screen or invalid selection.
- [x] Library, downloads, Now Playing, and offline playback remain usable through connectivity transitions.
- [x] Restores retains its existing online functionality.
- [x] Cover initial offline state and online/offline transitions, including losing connectivity with Restores selected.

## Backward compatibility

Prefer a client-only visibility change. Preserve backend restore APIs and their behavior for existing released iOS clients. Preserve restore requests, local data, and playback state; no forced app update.

## Validation

The simulator test opens Restores through More, disconnects, checks for a valid offline tab selection, reconnects, and opens More again. The cold-launch test checks the offline tab bar with a local session. Playback tests use a locally stored audio file while switching sheets. Connectivity changes come from a debug-only simulator fixture.

With the original tab logic, the disconnect test failed because Restores was still present. The updated implementation passed the disconnect and reconnect assertions.
