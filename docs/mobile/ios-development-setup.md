# iOS Development Setup

Quick guide to setting up the iOS development environment.

> **⭐ NEW**: You can now develop iOS apps entirely in VS Code! See [VS Code iOS Setup Guide](vscode-ios-setup.md) for the recommended workflow.

## Prerequisites

- macOS with Xcode 15+ installed
- Node.js 18+ (for backend)
- XcodeGen: `brew install xcodegen` (for project file management)
- Java 17+ for Swift model generation. The npm wrapper uses the generator version in `openapitools.json`.
- jq (for test fixtures): `brew install jq`

**Optional (for VS Code iOS development)**:

- xcode-build-server: `brew install xcode-build-server`
- Sweetpad extension for VS Code
- Swift extension for VS Code (swiftlang.swift-vscode)

## Initial Setup

### 1. Clone and Install

```bash
git clone <repo>
cd book_vault
npm install
```

### 2. Start Backend

```bash
# Start database
docker-compose up -d

# Start dev server (accessible to iOS Simulator)
npm run dev
# Server runs on http://0.0.0.0:3000
```

### 3. Open iOS Project

```bash
open ios/BookVault.xcodeproj
```

### 4. Generate Swift Models

```bash
# One-time or after OpenAPI changes
npm run api:generate:swift
```

### 5. Regenerate Xcode Project (After Adding/Removing Files)

**Important**: We use XcodeGen to manage the Xcode project file.

```bash
# After creating new Swift files or changing project structure
cd ios
xcodegen generate
```

This automatically discovers all Swift files in `ios/BookVault/` and updates the Xcode project.

**When to run this**:

- After creating new Swift files
- After deleting Swift files
- After moving files between folders
- After pulling changes that add/remove files

**You do NOT need to manually add files in Xcode!**

### 6. Run iOS App

In Xcode:

- Select iPhone simulator
- Press ⌘R to build and run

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

## Development Workflow

### Adding New Swift Files

1. **Create the file** in the appropriate folder:

   ```bash
   # Example: Create a new view
   touch ios/BookVault/Views/MyNewView.swift
   ```

2. **Regenerate Xcode project**:

   ```bash
   cd ios
   xcodegen generate
   ```

3. **Build in Xcode** (⌘B) or VS Code

**That's it!** XcodeGen automatically:

- Discovers the new file
- Creates the folder structure in Xcode
- Adds it to the build target

### Making API Changes

1. Update `docs/api/openapi.yaml`
2. Regenerate types: `npm run api:generate`
3. Regenerate Xcode project: `cd ios && xcodegen generate`
4. Implement backend changes
5. Update iOS code to use new models
6. Test integration

### Testing

**Backend**:

```bash
npm test
npm run test:contract  # Validate OpenAPI compliance
```

**iOS**:

- Use test fixtures in `test-fixtures/`
- Unit tests: ⌘U in Xcode
- UI tests: Select test scheme

## Troubleshooting

**iOS can't connect to backend**:

- Ensure using `http://localhost:3000` (not 127.0.0.1)
- Check firewall isn't blocking connections
- Verify backend is running: `curl http://localhost:3000/api/books`

**Swift generation fails**:

- Validate OpenAPI spec: `npm run api:validate`
- Check openapi-generator version: `openapi-generator version`
- Try cleaning: `rm -rf ios/BookVault/Generated/Models/*`

**Xcode build errors**:

- Clean build folder: Product > Clean Build Folder
- Delete DerivedData: `rm -rf ~/Library/Developer/Xcode/DerivedData`
- Regenerate Swift models: `npm run api:generate:swift`
- Regenerate Xcode project: `cd ios && xcodegen generate`

**Files not found / missing from Xcode**:

- This means the file wasn't added to the Xcode project
- Solution: `cd ios && xcodegen generate`
- XcodeGen will discover all Swift files automatically
