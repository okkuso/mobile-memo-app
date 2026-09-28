// Reserved for future schema versioning
// When adding new properties to @Model classes:
// 1. Always provide a default value so SwiftData can migrate lightweight.
// 2. If the store still fails to open, SharedDataManager moves it aside
//    (MemoApp.store.broken-<timestamp>) instead of deleting it, and starts empty.
// 3. Users can recover via the backup export/import in the settings tab (BackupView.swift).
