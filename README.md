# RASQ Client

プラグインベース・クロスプラットフォームSNSクライアント **RASQ** の Flutter アプリ(第一期)。
対応バックエンドは Fediverse / AT Protocol(Bluesky・Misskey・Mastodon)。プラグインUIは独自宣言型DSL(RRL)をWASM上で動かし、Dart側レンダラーが描画する。

- 実装計画・決定台帳: [`docs/PHASE1_PLAN.md`](docs/PHASE1_PLAN.md)
- サーバー側: 別リポジトリ `ORGATE-server`

## 構成(pub workspace モノレポ)

```
/                     rasq_client  — Flutterアプリ本体(ワークスペースルート)
  lib/app/            MaterialApp / go_router / Riverpod providers
  lib/shell/          レイアウト(モバイル/タブレット)・ヘッダー4種・グローバルナビ・サイドバー
  lib/features/       画面(home / search / vc / notifications / dm / settings / catalog)
  lib/mock/           M0〜M2用モックデータ
packages/
  rasq_models/        共通データモデル(Post/User/Media/Poll/ErrorCode/AccountId)
  rasq_design/        デザイントークン・テーマ・L2 Standard Components(ホスト実装)
  rasq_overlay/       Overlay Manager(階層・同時表示・クローズ挙動・競合ルール)+ プリセット
  rasq_store/         Store/Signal(アクション状態・既読・フォロー状態・キャッシュ)
```

今後追加予定: `rasq_plugin_api`(SnsPlugin契約/ActionRef/function.json)、`sns_bluesky` / `sns_misskey` / `sns_mastodon`、`rrl_core` / `rrl_renderer` / `plugin_runtime`。

## 開発

```bash
flutter pub get          # ワークスペース全体を解決
flutter analyze          # ルート + packages/*
flutter test             # アプリ
for p in packages/*; do (cd "$p" && flutter test); done
flutter run              # 起動。サイドバー →「コンポーネントカタログ (dev)」で部品一覧
```

Web クライアント(D-295 / D-456)は Central の `/app/` で配る形に作る(`--base-href /app/`、path の URL):

```bash
RASQ_CENTRAL_URL=https://central.example ORGATE_BASE_URL=https://orgate.example tool/web/build_web.sh
# → build/web を Central の CENTRAL_WEB_APP_DIR に置く(rasq-central docs/API.md 4c')
```

### 極低リソース版 (iPad・スマートフォン向け、D-875)

本番に配る Web 版は、通常版に極低リソース版を `tiny/` として同梱して作ります(ビルドは 2 回)。

```sh
RASQ_WEB_TINY=1 BASE_HREF=/ RASQ_CENTRAL_URL=… ORGATE_BASE_URL=… RASQ_WEB_APP_URL=… tool/web/build_web.sh
```

どちらを読むかは、読み込みの段(`web/flutter_bootstrap.js`)が開いた端末で決めます。iPhone / iPad / Android は極低リソース版、ほかは通常版です。ホストも画面の場所(`/home` など)も同じなので、ログインと保存は共有されます。`?build=tiny` / `?build=full` を付けて開くとそのブラウザで覚え、`?build=auto` で端末任せに戻ります。極低リソース版だけを比べる用に作るときは `RASQ_ULTRA_LOW_RESOURCE=true` を付けます(`RASQ_WEB_TINY` なしで)。

極低リソース版の Wasm を試すには、同梱ビルドに `RASQ_WEB_TINY_WASM=1` を足します。WebKit も試験対象に含めます。Flutter が WasmGC と WebGL に対応すると判定したブラウザでは Wasm が選ばれ、その他では同じ極低リソース版の JavaScript に切り替わります。対応するブラウザで比較するときは `?build=tiny&wasm=0` で JavaScript を指定できます。

- 画面は単一カラムで表示し、別のナビゲーションタブへ移ると前のタブの画面を破棄します。 ホームでは選択中のタイムラインだけを組み立て、`/home?tl=<id>` で戻る・進むや再読み込み時の選択を復元します。
- ホームのタイムラインは一度に最大 60 件まで保持します。新着の更新と古い投稿の読み込みは手動です。関連 TL、ノードで構成した TL、ホームの Swing / AsTell のプレビュー、未読バッジは省きます。
- 投稿の添付はボタンから開きます。画像ビューアーはサムネイルを優先します。Flutter の画像キャッシュは 8 MiB / 48 件で、動画・音声は手動再生です。この上限はブラウザ全体の使用メモリとは別です。
- RAi、ブラウザ内の埋め込みモデル、画像・動画エディター、Swing の作成、着せ替えの適用、プラグインの自動更新を省きます。SNS のログイン、閲覧、投稿、通知、DM、既存のセーフモードは利用できます。

プラグインのサイドロード(「WASMプラグイン試験 (dev)」から読み込む / スロットに登録する)は、**自分の開発者鍵で署名した
`.rasqpkg`(`rasq build` が隣に `.sig.json` を出す)とアプリ同梱のものだけフル機能**、ほかは**制限モード**
(通信 / GPU / `storage.unsafe` / interstitial・system の FOW / `composer.open`・`astell.share`・`mute.add`・`url.open` が閉、fuel は半分)。
試験画面の全権限は debug ビルドだけ。表は `lib/features/plugins/sideload_trust.dart`(D-308、rasq-sdk-sample `CONTRACT.md` §8)。

静的チェック(CI の `flutter` の analyze / `semgrep` / `osv` / `deny`。GitLab の SAST と秘密情報の検出は別に回る):

```sh
flutter analyze                                    # analysis_options.yaml: strict-casts + lint(packages/* も同じ規則)
cp -r .semgrep /tmp/semgrep-rules && semgrep --test --metrics=off /tmp/semgrep-rules   # 規則の例で規則そのものを確かめる(隠しディレクトリの中では見つからない)
semgrep scan --metrics=off --error --config .semgrep --exclude .semgrep --exclude build --exclude .dart_tool --exclude vendor lib packages test tool web
osv-scanner scan --lockfile pubspec.lock --lockfile tool/zstd-wasm/Cargo.lock   # 依存の既知の脆弱性
(cd tool/zstd-wasm && cargo deny check)            # Web 版 zstd wasm の Rust 依存 (deny.toml)
```

`.semgrep/` はこのコードベースの約束: ログに出るトークン、タイムアウトの無い HTTP 要求、ランタイムの
ネイティブ net.fetch / gpu.compute に渡す権限ゲート (`nativeFetchEnabled` / `effectiveFetchHosts` / `gpuComputeEnabled`)、接続先の照合の写し
(`fetchHostPermitted` の 1 か所だけ)、`launchUrl` の外部ブラウザ固定、外部コマンド、Web 版 Worker の
接続先 / リダイレクトの確認、`eval` / `innerHTML` / `dart:html`。確かめたうえでの例外は、その行の前に
`// nosemgrep: <規則の id> — 理由` と書く。

設計原則(抜粋):

- **状態はDSLの外**: 状態は `rasq_store` の Notifier に置き、コンポーネントは Props で受け取るだけ(SNSプラグイン → Store → Props)。
- **オーバーレイは必ず Overlay Manager 経由**: `showDialog` / `showModalBottomSheet` を直接呼ばない。
- **L2 Standard Component はホスト実装**: 画面側でも RRL 側でも同じ部品を使う。ジオメトリトークン(spacing・最小タップ域44dp)はプラグインから変更不可。
- **スケルトンローディング禁止**: ローディングサークル(`RasqLoading`)を使い、表示可能になったら一瞬で出す。
