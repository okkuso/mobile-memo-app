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

## Architecture

iOS memo app (sticky-note style) with a WidgetKit extension. Two Xcode targets share code via `Shared/`.

**Targets:**
- `MemoApp` (`com.widgetflexmemo.app`) — Main app with TabView (memo list + widget settings)
- `MemoWidgetExtension` (`com.widgetflexmemo.app.widget`) — Home screen widget

**Data layer:** SwiftData with App Groups (`group.com.widgetflexmemo.app.shared`). `SharedDataManager` is a `@MainActor` singleton that creates one `ModelContainer` backed by the shared App Group container. Both targets use the same SQLite store at `{App Group}/MemoApp.store`.

**Widget architecture:** Uses `AppIntentConfiguration` with `SelectMemoIntent` for user-configurable memo selection. The timeline provider converts `@Model` objects into plain `Sendable` structs (`MemoEntryData`, `WidgetSettingsData`) for timeline entries — never pass `@Model` objects across the widget boundary.

**Navigation:** Deep links (`memoapp://memo/{uuid}`) allow tapping a widget to open the corresponding memo in the app.

## Key Constraints

- iOS 17.0+, Swift 5, SwiftUI + SwiftData + WidgetKit
- UI language is Japanese
- The pbxproj was hand-crafted; maintain consistent UUIDs across all sections when editing
- `ColorExtension.toHex()`: call `.rounded()` on the Double **before** `Int()` conversion, not after
