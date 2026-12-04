# アプリの中の WebView でも RASQ の Safari 拡張を効かせる — 2026-12-05 (D-800)

ユーザー指定(2026-12-05): アプリの中の WebView で開くページ全部(Web カラム・埋め込み・登録・発見のブラウザ)でも、
RASQ の Safari 拡張(`ios/RasqRedirect`、SNS のページ → RASQ へ飛ばす / 帯を出す)を効かせる。

## 1. 何ができるか(調べた結果)

| 手段 | iOS / iPadOS | macOS | この拡張に使えるか |
|---|---|---|---|
| **WKWebExtension**(`WKWebExtensionController` を `WKWebViewConfiguration.webExtensionController` に入れる) | **18.4 以降**(シミュレーターは 26.5 で確かめた) | 15.4 以降 | **使える**。アプリに入っている `RasqRedirect.appex` の中身(JS・帯・対応表)をそのまま読める。ただし**背景のサービスワーカーは立ち上がらない**ので、マニフェストの背景の書き方だけ変えて読む(下の §2)。タブ・ウィンドウ・権限・ネイティブメッセージはアプリが受け持つ |
| WKWebView が Safari に入れた拡張をそのまま使う | **できない**。Safari の拡張は Safari の中だけで動き、アプリの WKWebView には届かない(Safari の設定で入れた / 許したものはアプリから見えない) | 同じ | — |
| `WKContentRuleList`(拡張のルールを入れる) | 11 以降 | 10.13 以降 | **使えない**。RasqRedirect は `declarativeNetRequest` もコンテンツブロッカーのルールも持たない(判断はサービスワーカーの JS)。入れるルールが無い |
| `WKUserScript`(拡張の content script を入れる) | どの版でも | どの版でも | **そのままでは使えない**。帯(`content/banner.js`)はサービスワーカーが `scripting.executeScript` で差し込むもので、`chrome.runtime` が無いと「このサイトでは止める」も動かない。判断の本体(対応表・設定)はサービスワーカー側。写して書き直すことになる(= 拡張を使う形ではない)ので、やっていない |
| その画面だけ `SFSafariViewController` で開く | どの版でも | (無い) | **確かめていない / 頼れない**。Apple の資料に、SFSafariViewController の中で Safari Web Extension が動くとは書かれていない(コンテンツブロッカーは動くと書かれている)。また Web カラムはプラグインごとのログインの置き場(D-635)・読む / 書く口(D-641 / D-642)が WKWebView に依っているので、置き換えられない |

→ **iOS / iPadOS 18.4 以降は WKWebExtension で拡張そのものを読む**。それより前の iOS、macOS(拡張のターゲットが無い。§4)、Android・Web では効かない。

## 2. 作り(D-800)

- ネイティブ: `ios/Runner/AppDelegate.swift` の `RasqWebExtensions`(iOS 18.4 以降だけ)。
  - 起動時に `RasqRedirect.appex` の中身(`manifest.json`・`_locales`・`icons`・`src`)を Application Support の `RasqWebExtension/` に写し、
    `WKWebExtension(resourceBaseURL:)` で読んで `WKWebExtensionController(configuration: .default())` に載せる。
    写すのは、**マニフェストの背景だけ書き換えるため**: Safari 版の背景は `background.service_worker` だが、アプリの WKWebView の
    WKWebExtension ではサービスワーカーの背景が立ち上がらなかった(iPadOS 26.5 のシミュレーター。`appExtensionBundle:` で読んでも
    `resourceBaseURL:` で読んでも同じで、背景の読み込みが終わらず、タブのイベントもネイティブメッセージも来ない)。同じスクリプトを
    非常駐の背景ページ(`"background": {"scripts": [<同じファイル>], "persistent": false}`)として読むと動く。JS は一字も変えない。
  - 拡張の置き場の名前(`uniqueIdentifier`)は固定(`jp.rasq.client.web-extension.redirect`)にして、拡張の設定・対応表が起動をまたいで残るようにする
    (アプリの中の拡張の置き場。Safari の拡張の設定とは別)。
  - WKWebView を作るときに、構成へこのコントローラーを入れる(D-635 のログインの置き場と同じ差し込み口 `rasqStoreInit`)。
  - 拡張から「タブ」として見えるのは、Dart が `rasq/web_extension` の `attach` で名指しした WebView だけ(Web カラム・埋め込み・
    登録・発見のブラウザ)。WebView が消えるとタブを閉じる。URL・読み込み中・タイトルの変化は `didChangeTabProperties` で知らせる
    (Safari 版の拡張は `tabs.onUpdated` と `webNavigation.onCompleted` で判断する)。新しいタブは「今のタブ」にしてから開いたことを知らせる
    (拡張は、今のタブがタブの一覧に入っているかを確かめる)。
  - 権限: マニフェストの `permissions`(storage / webNavigation / scripting / alarms / nativeMessaging)は許す。サイトの権限
    (`optional_host_permissions: https://*/*`)は **RASQ でログイン中の SNS のサイト(`https://<host>/*`)だけ**。Safari で利用者が
    サイトごとに許すのと同じ範囲で、ほかのページでは拡張は何もできない。
  - ネイティブメッセージ(`runtime.sendNativeMessage('rasq', {type: 'getHosts'})`)には、Safari の拡張のハンドラーと同じホストの一覧を返す
    (Dart の `safariRedirectHostsSyncProvider` が Keychain に書くのと同じ値)。
  - 拡張がタブを移す(`tabs.update`)とき: `https` はその WebView に読み込む、`rasq://` は Dart の `open` へ(アプリの中の画面)、ほかは断る。
- Dart: `lib/features/web/web_extension.dart`。
  - `rasq://` のうち WebView から開いてよいのは `rasq://account/<handle>` と `rasq://open#…` だけ(拡張が作るのはこの 2 つ)。
    連携の戻り・共有の受け取り・RAi への文字などは開かない。
  - 拡張からの `open` はそのまま開く(行き先を決めたのは拡張で、ページは触れない)。
  - **ページの中の `rasq://` のリンク**(拡張の帯の「RASQ で開く」、Central のページの「アプリで開く」など)は、ページが作ったものと
    見分けられないので、アプリの確かめの画面(「RASQ で開きますか?」+ リンク)を出し、「開く」を押したときだけ開く
    (Safari が外のアプリを開く前に聞くのと同じ)。WebView の移動そのものはいつも止める。

## 3. 安全性(`.semgrep/rasq-client.yml` の `rasq-client-launch-url-external` の約束)

- `launchUrl` の使い方は変えていない(アプリの中で `launchUrl` を開く所は増やしていない)。共有の FOW の「外部ブラウザー」は
  `LaunchMode.externalApplication`。
- ページがアプリの顔をして動かないように:
  - 拡張はアプリのコードではなく、Safari と同じ拡張(同じ審査・同じ権限の範囲)。ページの中に出る帯は拡張が Shadow DOM で描くもので、
    ページから押せるのはリンクだけ。そのリンクで開く前に、**アプリが自分の画面で確かめる**(ページはその画面を描けない・押せない)。
  - WebView から開ける場所は RASQ アカウントと共有リンクの着地だけ(どちらもふだん外のリンクから開ける場所)。
  - Web カラムのヘッダーの操作欄(D-801)は、今のページのホスト(🔒)を常に出す(押すと URL 全体)。帯「〇〇が開いたページ」も前のまま。

## 4. できていないこと・確かめていないこと

- **macOS**: アプリに Safari 拡張のターゲットが無い(拡張の中身は `ios/RasqRedirect` にだけある)。macOS 15.4 の WKWebExtension で
  同じことはできるが、macOS のアプリに拡張の中身を入れる(フォルダーごと Resources に写し `WKWebExtension(resourceBaseURL:)` で読む)
  作業が要る。今回はしていない。
- **iOS 18.4 より前**: 効かない(代わりの手段は §1 のとおり無い)。
- **Android / Web**: 効かない(Safari 拡張が無い)。
- **拡張の設定の画面**: アプリの中の拡張の設定(飛ばす / 帯 / 止めるサイト)は Safari の拡張の設定と別で、アプリの中から開く口はまだ無い
  (既定のまま: アカウントのページは飛ばす、投稿は帯、行き先は Central の Web のアカウントページ)。
- **実機**: シミュレーター(RASQ iPad Air、iPadOS 26.5)だけで確かめた。
- **背景の書き換え**: サービスワーカーの背景が立ち上がらないのが WebKit の今の制限なのか、アプリ側の設定の足りなさなのかは
  切り分けられていない(Apple の資料に、アプリの WKWebExtension でサービスワーカーが使えないとは書かれていない)。
  後の iOS で立ち上がるようになっても、背景ページとして読む今の形はそのまま動く。
- **シミュレーターで目で見たもの**: 投稿のページで拡張の帯が出る・「RASQ で開く」でアプリの確かめの画面が出る・アカウントのページで
  拡張が `rasq://open#u/…` に移す(アプリの `open` に届く)。届いた先の RASQ の画面は、ログインしていない状態だったので見ていない
  (行き先の振り分けはテストで確かめた)。
