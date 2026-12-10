# 版の名前の決まり (D-597)

アプリの中で見せる版の名前は `lib/app/release_name.dart` の `rasqReleaseName` 1 か所で定義する。サイドバーのバナーの横には番号の部分 `rasqReleaseVersion`(例 `β.1.10`)だけを出し、全体は長押しの説明に出す。

```
RASQ-client '<形容詞>' <段階>.<メジャーバージョン(16 進数)>.<それ以降>
```

- **形容詞**: メジャーバージョンごとに、思い付いた形容詞を 1 つ(例: `Unchained`)。
- **メジャーバージョン**: 16 進数で書く(10 → `a`、16 → `10`)。
- **段階の記号**: ベータ版は `β`、最終版は `ω`、買収直前版は `δ`。

いまの版: `RASQ-client 'Unchained' β.2.01`

## ストアの版との関係

- pubspec の `version`(ストアの版・ビルド番号)はこれとは別に管理する。版の名前を変えても、ストアの版は自動では変わらない。
- 不具合の報告に載る版は `--dart-define=RASQ_APP_VERSION`(`lib/app/error_journal.dart`)、設定 → 法的事項の版は `lib/features/settings/legal_screen.dart` の `rasqAppVersion` のまま。

## アプリの表示名

各プラットフォームの表示名は `RASQ`。applicationId / bundle id / パッケージ名 / バイナリ名(`rasq_client`)は、更新・署名・FCM が切れるので変えない。macOS は `PRODUCT_NAME` を変えず、Info.plist の `CFBundleDisplayName` / `CFBundleName` だけを `RASQ` にしている。
