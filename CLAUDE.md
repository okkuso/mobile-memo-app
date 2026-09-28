# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build Commands

```bash
# Build the main app
xcodebuild -project MemoApp.xcodeproj -scheme MemoApp -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' build

# Build the widget extension
xcodebuild -project MemoApp.xcodeproj -scheme MemoWidgetExtension -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' build
```

No test target exists yet. No package manager (SPM/CocoaPods) is used.

## Release

`python3 scripts/release.py release` archives, uploads, creates the App Store version, sets release notes from `scripts/release_notes/<locale>.txt`, attaches the build, and submits for review (auto-release after approval). Credentials live outside the repo in `~/Development/App Store Connect API/config.env` + `.p8`; never commit them. Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` (4 places each in the pbxproj) first. Details: `docs/RELEASE.md`.

## Architecture

iOS memo app (sticky-note style) with a WidgetKit extension. Two Xcode targets share code via `Shared/`.

**Targets:**
- `MemoApp` (`com.widgetfriendlymemo.app`) — Main app with TabView (memo list + widget settings)
- `MemoWidgetExtension` (`com.widgetfriendlymemo.app.widget`) — Home screen widget

**Data layer:** SwiftData with App Groups (`group.com.widgetfriendlymemo.shared`). `SharedDataManager` is a `@MainActor` singleton that creates one `ModelContainer` backed by the shared App Group container. Both targets use the same SQLite store at `{App Group}/MemoApp.store`. If the store fails to open (e.g. failed migration), `SharedDataManager` renames it to `MemoApp.store.broken-<timestamp>` and starts empty — it must never delete user data.

**Backup:** `MemoApp/BackupView.swift` exports all memos and widget settings as a versioned JSON file (`MemoBackupFile`, share sheet) and imports one via `fileImporter`, merging by memo `id` (newer `updatedAt` wins). The identifiers above changed twice before App Store release (`com.memoapp.app` → `com.widgetflexmemo.app` → current), so old dev builds hold data in a different App Group container that the store build cannot read.

**Widget architecture:** Uses `AppIntentConfiguration` with `SelectMemoIntent` for user-configurable memo selection. The timeline provider converts `@Model` objects into plain `Sendable` structs (`MemoEntryData`, `WidgetSettingsData`) for timeline entries — never pass `@Model` objects across the widget boundary.

**Navigation:** Deep links (`memoapp://memo/{uuid}`) allow tapping a widget to open the corresponding memo in the app.

## Key Constraints

- iOS 17.0+, Swift 5, SwiftUI + SwiftData + WidgetKit
- UI language is Japanese
- The pbxproj was hand-crafted; maintain consistent UUIDs across all sections when editing
- `ColorExtension.toHex()`: call `.rounded()` on the Double **before** `Int()` conversion, not after
