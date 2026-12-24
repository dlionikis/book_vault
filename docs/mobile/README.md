# iOS Mobile Documentation

> **Current development**: Start with [environment setup](ios-development-setup.md), the [architecture reference](architecture.md), and the [current iOS review](../plans/ios-current-standards-review.md). The [original implementation plan](../archive/ios-phases/mobile-ios-plan.md) is historical.

---

## Quick Links

| File                                                 | Purpose                     |
| ---------------------------------------------------- | --------------------------- |
| [ios-development-setup.md](ios-development-setup.md) | Environment setup           |
| [xcodegen-guide.md](xcodegen-guide.md)               | Adding/removing Swift files |
| [vscode-ios-setup.md](vscode-ios-setup.md)           | VS Code iOS development     |

## Implementation Reference

| File                                     | Purpose                       |
| ---------------------------------------- | ----------------------------- |
| [architecture.md](architecture.md)       | SwiftUI + MVVM patterns       |
| [api-integration.md](api-integration.md) | Swift API client examples     |
| [ios-features.md](ios-features.md)       | Background audio, lock screen |

## Common Commands

```bash
npm run api:generate:swift    # Generate Swift models
cd ios && xcodegen generate   # Regenerate Xcode project
npm run dev                   # Start backend
```
