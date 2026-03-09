# MemoApp 仕様書

## 概要

iPhoneのウィジェットでの文字サイズ・見た目のカスタマイズ性を最優先したメモアプリ。
Windows付箋アプリのようなシンプルな使い勝手を目指す。

- **プラットフォーム**: iOS 17.0+（iPhone / iPad）
- **フレームワーク**: SwiftUI / SwiftData / WidgetKit
- **言語**: Swift 5
- **UI言語**: 日本語

---

## プロジェクト構成

```
mobile-memo-app/
├── MemoApp.xcodeproj/           # Xcodeプロジェクト
├── MemoApp/                      # メインアプリターゲット
│   ├── MemoAppMain.swift         # アプリエントリポイント・TabView・ディープリンク処理
│   ├── MemoListView.swift        # メモ一覧画面
│   ├── MemoEditorView.swift      # メモ編集画面
│   ├── SettingsView.swift        # ウィジェット設定画面
│   ├── Assets.xcassets/          # アプリアセット
│   ├── MemoApp.entitlements      # App Groups設定
│   └── Info.plist                # URLスキーム設定
├── MemoWidget/                   # WidgetKit拡張ターゲット
│   ├── MemoWidget.swift          # ウィジェットバンドル定義
│   ├── MemoWidgetProvider.swift  # タイムラインプロバイダー
│   ├── MemoWidgetViews.swift     # ウィジェット表示ビュー
│   ├── MemoWidgetIntent.swift    # AppIntent設定
│   ├── Assets.xcassets/          # ウィジェットアセット
│   ├── MemoWidget.entitlements   # App Groups設定
│   └── Info.plist
├── Shared/                       # 共有コード（両ターゲット）
│   ├── Memo.swift                # メモデータモデル
│   ├── WidgetSettings.swift      # ウィジェット設定モデル
│   ├── SharedDataManager.swift   # データアクセス層
│   ├── ColorExtension.swift      # HEXカラー変換
│   └── Constants.swift           # 定数定義
└── docs/                         # ドキュメント
```

### ビルドターゲット

| ターゲット | Bundle ID | 種類 | 表示名 |
|-----------|-----------|------|--------|
| MemoApp | `com.memoapp.app` | アプリ | メモ |
| MemoWidgetExtension | `com.memoapp.app.widget` | Widget拡張 | メモウィジェット |

---

## データモデル

### Memo（SwiftData @Model）

| フィールド | 型 | デフォルト値 | 説明 |
|-----------|------|-------------|------|
| id | UUID | UUID() | 一意識別子 |
| title | String | "" | メモタイトル |
| content | String | "" | メモ本文 |
| createdAt | Date | Date() | 作成日時 |
| updatedAt | Date | Date() | 更新日時 |
| isPinned | Bool | false | ピン留め状態 |
| colorHex | String | "#FDFD96" | 背景色（HEX） |

### WidgetSettings（SwiftData @Model）

| フィールド | 型 | デフォルト値 | 説明 |
|-----------|------|-------------|------|
| id | UUID | UUID() | 一意識別子 |
| fontSize | Double | 14.0 | フォントサイズ（pt） |
| fontName | String | "default" | フォント名 |
| backgroundColorHex | String | "#FDFD96" | ウィジェット背景色 |
| textColorHex | String | "#333333" | テキスト色 |
| opacity | Double | 1.0 | 背景不透明度 |
| displayMode | String | "single" | 表示モード |
| selectedMemoId | UUID? | nil | 単一表示時の選択メモ |

### DisplayMode（enum）

| 値 | ラベル | 説明 |
|-----|--------|------|
| single | 単一メモ | 1つのメモを固定表示 |
| list | メモリスト | 複数メモをリスト表示 |

---

## データ共有（App Groups）

- **グループID**: `group.com.memoapp.shared`
- **ストアファイル**: `{App Group Container}/MemoApp.store`
- **管理クラス**: `SharedDataManager`（@MainActor シングルトン）
- アプリとウィジェットが同一のSwiftDataストアを参照

---

## 画面仕様

### メモ一覧（MemoListView）

- メモをピン留め順 → 更新日時順で表示
- 各行: カラードット、タイトル（または本文先頭30文字）、更新日、ピンアイコン
- 検索バー: タイトル・本文をインクリメンタル検索
- スワイプ削除
- 「＋」ボタンで新規メモ作成
- 空の場合: "メモがありません" メッセージ表示

### メモ編集（MemoEditorView）

- タイトル入力欄
- 本文テキストエディタ（複数行）
- カラーピッカー（7色プリセット）
- ピン留めトグル（ツールバー）
- 削除ボタン（確認ダイアログ付き）
- **自動保存**: タイトル・本文・カラー変更時に即座に保存

### 設定（SettingsView）

| セクション | 項目 | 操作 | 範囲 |
|-----------|------|------|------|
| 表示設定 | フォントサイズ | スライダー | 8〜32pt（1pt刻み） |
| 表示設定 | フォント | ピッカー | 5種類 |
| 表示設定 | 表示モード | セグメント | 単一メモ / メモリスト |
| カラー設定 | 背景色 | カラーグリッド | 9色 |
| カラー設定 | テキスト色 | カラーグリッド | 9色 |
| カラー設定 | 不透明度 | スライダー | 0〜100%（5%刻み） |
| メモ選択 | 表示メモ | リスト選択 | ※単一モード時のみ表示 |
| プレビュー | ウィジェット外観 | 表示のみ | — |

設定変更時、`WidgetCenter.shared.reloadAllTimelines()` でウィジェットを即時更新。

---

## フォント一覧

| 識別名 | 表示名 | 種類 |
|--------|--------|------|
| default | デフォルト | システムフォント（SF Pro） |
| Hiragino Sans | ヒラギノ角ゴ | 日本語ゴシック体 |
| Hiragino Mincho ProN | ヒラギノ明朝 | 日本語明朝体 |
| Courier | Courier | 等幅セリフ |
| Menlo | Menlo | 等幅サンセリフ |

---

## カラープリセット

### メモ用（7色）

| HEXコード | 色名 | 用途 |
|-----------|------|------|
| #FDFD96 | イエロー | デフォルト |
| #FFB3BA | ピンク | — |
| #BAFFC9 | グリーン | — |
| #BAE1FF | ブルー | — |
| #E8BAFF | パープル | — |
| #FFE4BA | オレンジ | — |
| #FFFFFF | ホワイト | — |

### ウィジェット設定用（9色）

上記7色に加えて:

| HEXコード | 色名 |
|-----------|------|
| #333333 | ダークグレー |
| #666666 | ミディアムグレー |

---

## ウィジェット仕様

### 基本情報

- **種別**: AppIntentConfiguration
- **識別子**: "MemoWidget"
- **対応サイズ**: Small / Medium / Large
- **更新間隔**: 15分
- **設定**: AppIntent（SelectMemoIntent）でメモ選択可能

### 表示モード別レイアウト

#### 単一メモモード

| サイズ | タイトル行数 | 本文行数 |
|--------|-------------|---------|
| Small | 1行 | 3行 |
| Medium | 1行 | 4行 |
| Large | 2行 | 12行 |

- タイトル: 設定フォントサイズ+2pt、太字
- 本文: 設定フォントサイズ、80%不透明度

#### リストモード

| サイズ | 表示メモ数 | 表示内容 |
|--------|----------|---------|
| Small | 3件 | カラードット + タイトル |
| Medium | 5件 | カラードット + タイトル（太字） + 本文プレビュー |
| Large | 8件 | カラードット + タイトル（太字） + 本文プレビュー |

### カスタマイズ項目

ウィジェットに反映される設定:
- フォントサイズ / フォント種類
- 背景色 + 不透明度
- テキスト色
- 表示モード（単一 / リスト）
- 選択メモ（単一モード時）

---

## ディープリンク

| スキーム | フォーマット | 動作 |
|---------|-------------|------|
| memoapp | `memoapp://memo/{UUID}` | 指定メモの編集画面へ遷移 |

- ウィジェットタップ時にディープリンクで該当メモを開く
- MemoAppMainで処理、NavigationStackでMemoEditorViewへ遷移

---

## 今後の拡張予定

- Android版（Kotlin + Jetpack Glance）
