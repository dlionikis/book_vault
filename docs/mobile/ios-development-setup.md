# iPhone development setup

Install Node.js 24, Docker, Xcode with an iOS 26.1 or later SDK and an iPhone simulator runtime, XcodeGen, SwiftLint and Java 17 or later for Swift model generation. The app targets iOS 17 and uses Swift 6. The development machine used for the December review runs Xcode 27.3. [Project prerequisites and local database setup](../../README.md)

From the repository root, install dependencies with `npm ci`. Follow the local database setup linked above to configure the environment, apply migrations and seed the development account. Start the backend in one terminal.

```bash
docker compose up -d postgres
npm run dev
```

Open the app from a second terminal at the repository root.

```bash
brew install xcodegen swiftlint
(cd ios && xcodegen generate)
open ios/BookVault.xcodeproj
```

Select the BookVault scheme and an installed iPhone simulator, then press ⌘R. Debug uses the Mac's local server through simulator localhost. A physical iPhone has its own localhost. For testing against the deployed service, use the signed Release build below.

## Validation

```bash
npm run validate:ios
npm run ios:test:ui
npm run validate:full
```

The full validation gate includes database-backed suites. The separate UI scheme includes seeded flows and offline fixtures. Use `xcrun simctl list devices available` to find a simulator and set IOS_SIMULATOR_ID when selecting a specific destination. [Testing guide](../testing.md)

## Signed ad-hoc distribution

From the repository root on your Mac, run:

```bash
npm run ios:adhoc
```

This builds the **BookVault-Production** scheme for a physical iPhone in Release, archives it, and exports an IPA for registered devices. The latest successful export is available at `ios/build/adhoc/BookVault.ipa`. Each run keeps its own files under `ios/build/adhoc/`.

To run individual steps:

```bash
npm run ios:build:device   # Build a signed .app
npm run ios:archive        # Build and archive
npm run ios:export:adhoc   # Export the latest archive from this checkout
```

To export an existing Organizer archive, use `npm run ios:export:adhoc -- "/path/to/BookVault.xcarchive"`.

Install the Apple Distribution certificate and its private key in Keychain and the matching ad-hoc provisioning profile in Xcode. The default profile is `ad-hoc-2026-12-01`. When you renew it, set `IOS_ADHOC_PROFILE` to the new profile name or UUID for the build or archive command. Export uses the certificate and profile embedded in the chosen archive. The existing `npm run ios:build` builds for the simulator.
