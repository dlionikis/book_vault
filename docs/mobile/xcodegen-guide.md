# Maintaining the Xcode project

Edit the XcodeGen specification when changing target membership, build settings, signing, the scene manifest or schemes. Swift source groups discover files under BookVault, BookVaultTests and BookVaultUITests. Generated model sources and preview resources have their own inclusion rules. [Project specification](../../ios/project.yml)

Run from the repository root after adding, moving or removing files.

```bash
brew install xcodegen
(cd ios && xcodegen generate)
git diff -- ios
open ios/BookVault.xcodeproj
```

Review and commit the generated project changes with the sources that need them. XcodeGen also writes the shared Info.plist from the specification. Debug derives its local-networking plist at build time. The Release configuration uses the shared plist.

| Scheme               | Use                              |
| -------------------- | -------------------------------- |
| BookVault            | Debug development and unit tests |
| BookVault-UITests    | UI automation                    |
| BookVault-Production | Release builds and archives      |

If Xcode cannot find a newly added type, check its path against the target's source rules, regenerate and rebuild that scheme. After an API contract change, run `npm run api:generate` before regenerating the project. [API integration](api-integration.md) · [Signing and distribution](ios-development-setup.md)
