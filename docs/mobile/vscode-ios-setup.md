# Editing the iPhone app in VS Code

Open the repository root. Install the Swift extension, Sweetpad and xcode-build-server. Xcode supplies the toolchain, SDK and simulator. Use the same active Xcode selection as the command-line build. [Environment setup](ios-development-setup.md)

```bash
brew install xcode-build-server
xcode-select -p
xcodebuild -version
(cd ios && xcodegen generate)
```

The checked-in Sweetpad settings select ios/BookVault.xcodeproj, the BookVault scheme and Debug. In the command palette, run **Sweetpad: Generate Build Server Config**, then select an installed iPhone simulator and build. Choose **Debug iOS App** in Run and Debug to attach LLDB. [Workspace settings](../../.vscode/settings.json) · [Debugger configuration](../../.vscode/launch.json)

If SourceKit cannot resolve a type, check that Xcode builds the same scheme, regenerate the project after source moves, then regenerate the build server configuration. Run repository npm commands in the root terminal. [XcodeGen guide](xcodegen-guide.md)
