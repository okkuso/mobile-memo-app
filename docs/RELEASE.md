# リリース手順(App Store 公開の自動化)

`scripts/release.py` が、アーカイブ → App Store Connect へのアップロード → バージョン作成 → リリースノート設定 → ビルド紐付け → 審査提出 → 承認後の自動公開 までを行う。ブラウザ操作は不要。

## 事前準備(初回のみ)

1. App Store Connect > ユーザとアクセス > 統合 > App Store Connect API で **チームキー**(アクセス権: App Manager)を作成する。
2. 次の場所に設定ファイルとキーを置く。**リポジトリには絶対に入れない**。

```
~/Development/App Store Connect API/
├── config.env
└── AuthKey_XXXXXXXXXX.p8
```

`config.env` の内容:

```
ASC_ISSUER_ID=<Issuer ID>
ASC_KEY_ID=<Key ID(10桁)>
ASC_KEY_FILE=AuthKey_XXXXXXXXXX.p8
```

別の場所に置く場合は環境変数 `ASC_CONFIG=/path/to/config.env` で指定する。

必要なもの: Xcode(`xcodebuild`)、Python 3.9 以上、`openssl`。外部パッケージは不要。

## 通常のリリース

1. `MemoApp.xcodeproj/project.pbxproj` の `MARKETING_VERSION`(4か所)と `CURRENT_PROJECT_VERSION`(4か所)を上げる。ビルド番号は前回より大きくする。
2. `scripts/release_notes/ja.txt` にリリースノートを書く(他言語は `<locale>.txt` を追加)。
3. 実行する。

```bash
python3 scripts/release.py release
```

これで承認後に自動公開される。手動公開にしたい場合は `--manual-release` を付ける。

## サブコマンド

| コマンド | 内容 |
|---|---|
| `status` | バージョン・ビルド・審査提出の状態を表示 |
| `upload` | Release 構成でアーカイブし、App Store Connect にアップロード |
| `submit` | バージョン作成、リリースノート、輸出コンプライアンス、ビルド紐付け、審査提出 |
| `release` | `upload` → `submit` |

オプション: `--version 1.2 --build 3` で pbxproj の値を上書き、`--no-submit` で審査提出の直前まで、`--manual-release` で承認後に手動公開。

`submit` はビルドの処理完了(通常 10〜30 分)を最大 60 分まで待つ。すでに提出済みのバージョンや審査中の提出があれば、重複作成せずにそのまま使う。

## 使っている App Store Connect API

認証は ES256 の JWT(`openssl dgst -sign` で署名、有効期限 19 分)。

| 目的 | エンドポイント |
|---|---|
| アプリ特定 | `GET /v1/apps?filter[bundleId]=` |
| バージョン確認・作成 | `GET /v1/apps/{id}/appStoreVersions`, `POST /v1/appStoreVersions` |
| リリースノート | `GET .../appStoreVersionLocalizations`, `PATCH/POST /v1/appStoreVersionLocalizations`(`whatsNew`) |
| ビルド待ち | `GET /v1/builds?filter[app]=&filter[preReleaseVersion.version]=&filter[version]=` |
| 輸出コンプライアンス | `PATCH /v1/builds/{id}`(`usesNonExemptEncryption: false`) |
| ビルド紐付け | `PATCH /v1/appStoreVersions/{id}/relationships/build` |
| 審査提出 | `POST /v1/reviewSubmissions`, `POST /v1/reviewSubmissionItems`, `PATCH /v1/reviewSubmissions/{id}`(`submitted: true`) |

`MemoApp/Info.plist` に `ITSAppUsesNonExemptEncryption = false` を入れてあるので、次のビルドからは輸出コンプライアンスの設定は不要になる(スクリプトは未設定の場合のみ API で補う)。

## 開発ビルドの動作確認について

新しい iPhone で Xcode の開発ビルドが起動せず、端末ログに `Launchd job spawn failed (error 85)` と
amfid の `The provisioning profile requires online authorization (0xe8008026)` が出る場合は、署名ではなく端末側の状態が原因。
設定 > プライバシーとセキュリティ > デベロッパモード を一度オフにしてオンに戻す(再起動あり)と直る。2026-09-28 に iPhone 18 Pro で確認。

## 履歴

| バージョン | 日付 | 内容 |
|---|---|---|
| 1.0 (1) | 2026-03-09 | 初回リリース |
| 1.1 (2) | 2026-09-28 | バックアップの書き出し・読み込み、ストア破損時にデータを消さない修正。`release.py` で初めて審査提出まで自動化 |
