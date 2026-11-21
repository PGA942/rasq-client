# プラグインから Web ページ・文字の読み取り・埋め込みを使う — 2026-11-21 の設計

表示まわりの調整 (D-621〜D-632) のあとに出た、新しい機能の設計。**まだ実装していない**(この文書と質問への答えで方針を決めてから、回ごとのブランチで入れる)。
台帳の番号は D-633 から(2026-11-21 に origin/main で D-632 までと確かめた)。SDK の契約は v0.27、Judge は J-030 から。

ユーザーの要望(4 つ):

1. **＋ の FAB にプラグインのボタンを並べられる**(`RadialCreateFab`、`lib/features/home/create_fow.dart`)。
2. **Web ページを操作する**。例:「FAB のボタンを押すと X の投稿フォームがカラムに出て、RASQ で入力して送信を押すと、その内容が入った X の投稿フォームが出る」。
3. **文字を読む(OCR)**。Web ページの画面やメディアの文字。
4. **埋め込みの引用**。埋め込みの仕組みを持つサービス(X の投稿など)は、引用を枠の中の WebView で見せる。

---

## 0. 前提(今あるもの)

| もの | 今の形 | 場所 |
|---|---|---|
| ＋ の FAB | タップで決まったもの、長押し / ホバーで最大 7 つの丸ボタン。並べ替えの FOW(`_FabEditor`)で足す / 外す。アクションの id は `post` / `post:<accountKey>` / `rasq` / `swing` / `astell` の 5 種類だけで、プラグインは入れられない | `lib/features/home/create_fow.dart`(`createActionInfo` / `createActionPalette` / `runCreateAction`) |
| プラグインが URL を開く | `url.open`(http / https だけ、**外のブラウザ**で開く)。制限モード(署名のないサイドロード)では閉じている | SDK `docs/slots.md` §4、client `lib/features/plugins/slot_plugins.dart:931` |
| アプリの中のブラウザ | `webview_flutter`、JavaScript は有効、**Cookie はアプリ全体で 1 つ**(分けていない)。プラグインからは使えない | `lib/features/onboarding/sns_discover_screen.dart` の `_InAppDiscoverBrowser` |
| 画面の写し | `rasq/web_snapshot` の `captureVisible`(iOS / macOS = `WKWebView.takeSnapshot`、Android = WebView を描く)で見えている範囲を JPEG で撮り、Dart がスクロールしながら最大 8 画面ぶんつなぐ。撮れない端末は、JavaScript で読んだ**文字とその位置**(`PageTextItem`)だけの見取り図。写しはメモリだけ | `lib/features/onboarding/web_snapshot.dart`(D-552) |
| OCR | **無い**(Vision も ML Kit も入っていない) | — |
| 埋め込み(oEmbed) | **無い**。投稿の中の URL はリンクのまま | — |
| プラグインの権限 | マニフェストの `permissions` + `network.hosts`、配布物の目次の `safety.permissions`(権限ごとの用途の理由)。プラグインページの**常設の安全性のブロック**(`SafetyBlock`、D-033)を畳まない。権限の種類ごとにまとめて出す(`PermissionKind`、D-137)。最後に許したものより広がる更新は自動で有効にしない(`PluginScope.wideningOver`) | `lib/features/store/store_models.dart` / `plugin_scope.dart` |
| 審査 | Judge の 4 段(1 段目 = 決定論のチェック、2 段目 = 宣言が用途に釣り合うかのモデルの判定、3 段目 = 大きな更新の深い読み、4 段目 = 人)。自動で書けるのは承認だけ | `~/dev/rasq-judge/README.md` |
| スロット | `slots.json` に予約だけの面(`composer.action` / `screen.overlay` …)はあるが、FAB の面は無い | SDK `schema/slots.json` |

---

## 1. 規約の確認 — 「規約違反の責任はプラグインの開発者」は書かれているか

**結論: その形では書かれていない。** 近いことは書いてあるが、「開発者に全部の責任を負わせる」ことは、むしろ**わざと書かない**と決めてある。

調べたもの: client の `docs/LEGAL_DESIGN_2026-09-17.md`、公開している文書の正本 `assets/legal/rasq.terms.md` / `rasq.store.md` / `rasq.developer.md`、
Obsidian の「RASQ/規約設計/2026-10-07/」(01 利用規約案・04 プラグインストア・開発者条件案・07 SNS プラグイン規約)。

### 書かれていること

| 文書 | 条 | 中身 |
|---|---|---|
| 利用規約 | 第3条 1項 | 外部 SNS での操作には**その SNS の規約**が適用される。RASQ は運営主体とは別 |
| ストア利用条件(A) | 第1条 3項 | プラグインで接続するサービスには、そのサービスの条件も適用する |
| ストア利用条件(A) | 第6条 1項 | 権利侵害・法令違反・**接続先からの正当な要請**などがあれば、警告・検索から外す・新規取得の停止・特定の版の利用制限ができる。緊急なら先に止めて、後で理由を知らせる |
| ストア利用条件(A) | 第6条 4項 | 止めたことへの異議は利用者の問い合わせ窓口から(窓口は［要確定］) |
| 開発者条件(C) | 第1条 3項 | 開発者は「開発・正確な説明・保守・**権利処理**・技術的な問い合わせ」を受け持つ |
| 開発者条件(C) | 第3条 2項 | 認証情報の不必要な取得・未申告の外部送信・同意前の権限の利用・公開操作の偽装などの禁止 |
| 開発者条件(C) | 第4条 4項 | 審査を通っても、第三者の権利を侵害しないことの保証にはならない |
| 開発者条件(C) | 第6条 2項 | 違反や危険に応じて、警告・版の停止・掲載終了・開発者権限の制限ができる |
| 開発者条件(C) | 第6条 4項 | **「双方は、それぞれの責任により…責任を負います。全ての紛争・第三者請求を一方へ無条件に負担させる補償条項は設けません」** |

### 書かれていないこと

1. **開発者が接続先のサービスの規約(X の利用規約・開発者規約など)を守る義務**。「権利処理」はあるが、「接続先の規約に沿って作る」は無い。
2. **接続先の事業者や権利者からの申し立ての受付**(フォーム・窓口)。止める理由に「接続先からの正当な要請」はあるが、受け付ける口が無い。窓口の欄はどれも［要確定］のまま。
3. **Web ページを操作するプラグインの禁止事項**(パスワード欄・Cookie に触る、送信を代わりに押す、など)。

### 建て付けの案

「開発者が全部負う」は、第6条4項で外した形(消費者契約法を踏まえて、無条件の肩代わりは書かない)と矛盾するので戻さない。
代わりに、**「自分の作ったものが接続先の規約に反していれば、それは開発者の責任」が自然に読める**ように、開発者条件の第3条に次の 2 項を足す(文は案)。

> 6. 外部のサービス(SNS、Web サイト、その API・埋め込み・投稿用のリンクの仕組みを含みます)に接続し、表示し、または操作するプラグインは、そのサービスの利用規約・開発者向けの規約・API の利用条件に沿うように作り、申告した対象のサービスと操作の範囲を超えて動かしてはなりません。審査の通過は、接続先の規約に適合していることの確認ではありません。
>
> 7. 接続先の事業者または権利者から、プラグインの動作がその規約や権利を侵害するとの申し立てがあったときは、運営者はストア利用条件第6条に従って配信や機能を制限することがあります。その場合、申し立ての要旨を開発者に知らせ、説明と修正の機会を示します。

あわせて、ストア利用条件(A)第6条に「接続先・権利者からの申し立ては［窓口］から受け付ける」を足し、**誰でも出せる申し立てのフォーム**を用意する。

**ユーザー決定(2026-11-21)**: 方向は「義務と差し止めを足す」。ただし法務の確認の結果しだいで厳しくなるので、**規約の文は今は直さない**。
先に、どんな確認が要るかを §1.1 にまとめる(有料の弁護士への相談はなるべく避けたい)。機能の実装は規約を待たずに進め、ストアで配る前に規約を入れる。

### 1.1 規約の文を変える前に要る確認

確かめること(論点)と、それぞれ**どこで確かめられるか**。有料の相談が要りそうなものは 3 つ(①③④)で、まとめて 1 回で聞けるように質問票にする。

| # | 論点 | なぜ要るか | 確かめ方(安い順) |
|---|---|---|---|
| ① | 開発者が個人(事業としてではない)のとき、開発者条件は**消費者との契約**になるか。足す 2 項はその場合も有効か | 消費者契約法の 8〜10 条(責任を免除する条項・一方的に不利な条項は無効)。足すのは「義務」と「止める手続」で免責ではないので当たりにくいはずだが、審査料を取るので確かめたい | 消費者庁の逐条解説を読む(無料)→ 残った点を相談 |
| ② | 差し止めの手続が、**情報流通プラットフォーム対処法**(旧プロバイダ責任制限法、2025-04 から)の「送信を止めたときの責任の制限」の条件と合っているか。プラグインの配信がこの法律の対象(特定電気通信)に当たるか | 当たるなら、申し立てを受けて止めるときに開発者へ照会して反論の期間を待つ(旧法では 7 日)、といった手順に合わせておくと、止めたことで開発者から責任を問われにくい | 総務省の解説・ガイドライン(無料)。届出のときと同じく総合通信局の窓口で聞ける(無料) |
| ③ | 「接続先の規約に違反する」だけで、RASQ が止める理由になるか | 規約違反は X と利用者の間の契約の話で、RASQ に対する権利侵害とは限らない。今の第6条1項(権利侵害・法令違反・接続先からの正当な要請)で足りるか | 有料の相談(①④と一緒に) |
| ④ | 書き込む・読む口(`web.fill` / `web.read`)を持つプラグインを配ることで、運営が**利用者の規約違反を手伝った**ことにならないか | 送信はユーザーが押す・宣言の範囲だけ・人の審査・申し立てで止める、の作りで足りるかの確かめ | 有料の相談(①③と一緒に) |
| ⑤ | X の開発者向けの規約(Developer Agreement・表示の決まり)で、Intent と oEmbed を使うときに守ること | 埋め込みの表示の仕方、答えのキャッシュの期限など | X の公式の文書を読む(無料、こちらでできる) |
| ⑥ | 埋め込みで、見ている投稿や端末の情報が X などへ送られること | **電気通信事業法の外部送信規律**(2023-06 から。届出をした事業者は、外部へ送られる利用者の情報を公表・通知する)。プライバシーポリシーの第4項に書く要否 | 総務省の外部送信規律の解説・Q&A(無料)、総合通信局の窓口(無料) |

安い窓口の候補(料金と日程は使う前に確かめる): 自治体の無料法律相談(30 分ほど)、弁護士会の法律相談センター(30 分で数千円ほど)、
よろず支援拠点(無料、専門家の派遣あり)、INPIT の知財総合支援窓口(無料、著作権・ライセンスの寄りのことだけ)。
②⑤⑥は条文と公式の解説を読んで、こちらで下書きの答えを作れる(第5回の前に)。**ユーザー回答(2026-11-21)**: 法務のレビューは**まだ受けたことがない**(お金が無い)。da567aa5 のコミットの「外部の法務レビュー」は、専門家のレビューではない。
なので、①③④も、まずは条文・公式の解説・ほかのストアの開発者規約(Chrome ウェブストア・Firefox アドオン・Google Play・Apple)の同じ条項との比べで、こちらが下書きの答えを作る。
それでも残った点だけを、無料の窓口(自治体の無料法律相談・よろず支援拠点)に 1 回で聞ける質問票にまとめる。

---

## 2. 全体の形 — 「弱い口から先に」4 段

X には公式の **Web Intent**(`https://x.com/intent/post?text=…&url=…` で投稿フォームに文が入った状態で開く)と、公式の**埋め込み**
(oEmbed `https://publish.twitter.com/oembed?url=…`・`widgets.js`)がある。要望 2 と 4 の例は、これだけで規約の範囲で作れる。
X の規約は、公開された口以外からの自動の操作やスクレイピングを禁じているので、**ページの中身に触る口は別の、ずっと強い権限**にする。

| 段 | できること | プラグインがページに触れるか | 権限 | 審査 |
|---|---|---|---|---|
| **A 開く** | 決まった URL(Intent など)を RASQ の**Web カラム**で開く / 開き直す / 閉じる。送信はユーザーがページの中で押す | 触れない。URL もページの中身も返さない | `web.open` | 通常(1〜3 段目で済む) |
| **B 埋め込む** | 投稿の中の URL を、宣言した oEmbed の口で埋め込みにする | 触れない。描くのはホスト | `web.embed` | 通常。埋め込みの口とその先のホストを 2 段目で見る |
| **C 読む** | Web カラムの画面の文字を読む(ページの文字 + OCR)。メディアの文字を読む(OCR) | **読む**(毎回ユーザーが許したときだけ、文字だけ) | `web.read`(Web)/ `ocr`(メディア) | `web.read` は**人(4 段目)まで必ず回す**。`ocr` は通常 |
| **D 書き込む** | Web カラムの入力欄に文字を入れる | **書く**(入れるだけ。押さない・読まない) | `web.fill` | **人まで必ず回す**。ユーザーはドメインごとに許す |

**どの段でも作らないもの**: 任意の JavaScript を動かす口、ボタンを押す・フォームを送る口、Cookie / ローカルストレージ / パスワード欄に触る口、
ページの URL の履歴を渡す口。送信は**いつもユーザーがページの中で押す**。

### 2.1 例(要望 2)の流れ — 段 A だけで作れる

1. ユーザーが ＋ の扇の「X に投稿」(プラグインのボタン)を押す。
2. ホストが `fab.action` を呼ぶ → プラグインは `web.open {url: "https://x.com/compose/post"}` で Web カラムを開き、その上に自分の入力の FOW(`fow.open`、Input + 送信)を出す。
3. ユーザーが RASQ の FOW で書いて送信 → プラグインは `web.navigate {surface, url: "https://x.com/intent/post?text=…"}`。
4. Web カラムに、文が入った X の投稿フォームが出る。**ユーザーが X の「ポスト」を押す**。プラグインには「閉じた」しか届かない。

Web カラムには、ふだん使っている X のログイン(Cookie)が載る(§3)。プラグインはページに触れないので、それを読めない。

---

## 3. Web カラムと Cookie の分け方

### 3.1 Web カラム

- 幅の広い画面では**第3カラム**に開く(`openPageInPanes`、ほかのページと同じ previous / current の交互、D-057)。狭い画面は全画面のルート。
- ヘッダーは `RasqPageHeader`(< だけで戻る、✕ は出さない)。ヘッダーに**今のドメインと 🔒**、その下に細い帯「**〇〇(プラグイン名)が開いたページ**」を常に出す。
  帯を押すと、そのプラグインの権限(§5 の安全性のブロックの Web の行)を出す。
- ページの中の移動は自由(ユーザーがふつうに使う)。ただし `https` だけ。マニフェストの `web.hosts` の外へ出たら、帯を「プラグインの宣言の外のページ」に変え、
  段 C / D の口はそのページでは閉じる。
- プラグインの FOW(`fow.open`)は、Web カラムの面の**子**として同じカラムに出る(今の「呼んだ面の子」の作法、`docs/slots.md` §5)。
- 実装は `_InAppDiscoverBrowser` の WebView の部分を `lib/features/web/web_column.dart`(新しい)に切り出し、発見の画面とプラグインで使い回す。

### 3.2 Cookie(ログイン)の置き場

| 置き場 | 使うところ | 中身 |
|---|---|---|
| **RASQ のブラウザ**(残る) | Web カラム(段 A / C / D)とアプリの中のブラウザ | 分け方は**設定で選ぶ**(下)。**セーフモードのときはプラグインごと**に固定 |
| **埋め込み用**(残らない) | 埋め込み(段 B) | Cookie を持たない使い捨ての置き場。サードパーティの Cookie も切る。埋め込みの中から誰がログインしているかが分からない |

**ユーザー決定(2026-11-21)**: 「セーフモードではプラグインごと、それ以外は設定で変えられる」。

- 設定「Web ページのログインの分け方」(全ての設定 → プラグイン): **プラグインごと** / **RASQ アカウントごと**(既定、ユーザー決定 2026-11-21)/ **アプリ全体で 1 つ**。
  - プラグインごと = プラグインを消すとそのログインも消える。ほかのプラグインの Web カラムからは見えない。
  - 切り替えたときは、前の置き場を消すかどうかを聞く(ログインし直しになるので)。
- **セーフモードのとき**は、設定に関係なくプラグインごと。セーフモードの作りは下の §3.3。
- プラグインのページの安全性のブロックの Web の行に、今の分け方(「このプラグインだけのログイン」など)を出す。

### 3.3 セーフモード = 「機能ごとに発行する」作りの延長

**ユーザー決定(2026-11-21)**: 「トークンを各機能ごとに発行するモードがあったので、その延長で制限する」。

もとにする作り(ユーザーが確認、2026-11-21): **通知専用のアクセストークン**(D-239 / Central S-014、`lib/backend/notify_api.dart`・
`lib/features/settings/notify_token_screen.dart`)。RASQ アカウントの通常のトークンとは別に、**通知だけ**ができる根のトークンを発行し、
その**配下**に、マクロ用・AsTell 用(`scopes` = `macro` / `astell`)のトークンを機能ごとに出す。配下はできることがその機能だけに絞られ、
根を失効すると配下も一緒に失効する。有効なのは 16 個まで。画面には「発行済みのトークン」の一覧と「失効する」がある。

これを Web ページのログインに当てはめる:

| 通知のトークン | Web ページのセーフモード |
|---|---|
| 根 = 通知専用のトークン | 根 = その RASQ アカウントの「Web ページの置き場」 |
| 配下 = 機能ごと(`macro` / `astell`) | 配下 = **プラグインごと**の置き場。使えるのはそのプラグインの `web.hosts` のドメインだけ(**スコープ = 宣言したドメイン**) |
| 配下は自分のスコープの外を開けない(403) | 配下の置き場は、宣言の外のドメインの Cookie を残さない(Web カラムを閉じたら消す)。段 C / D の口も宣言の外では閉じる(§4.4 / §4.5) |
| 根を失効 → 配下も失効 | 根を消す → そのアカウントのプラグインのログインを全部消す |
| 「発行済みのトークン」の一覧と失効 | 「発行済みのログインの置き場」の一覧(プラグイン・ドメイン・最後に使った日)と「消す」 |
| 有効 16 個まで | 置き場も 16 個まで(**推測**: 同じ数に揃えた。超えたら、最後に使った日が古いものを消すか聞く) |

- **セーフモードの切り替え**: 「全ての設定 → プラグイン → Web ページのログイン」に置く。オンの間は §3.2 の分け方の設定を灰色にし、「セーフモードではプラグインごと」と出す。
- **いつもセーフモードの扱いにするもの**: 見守り(チャイルドセーフ)の子の端末、書き込む口(`web.fill`)・読む口(`web.read`)を持つプラグイン(ユーザー決定 2026-11-21: 強い権限は、設定がどれでもプラグインごと)。
- **置き場は端末の中だけ**。通知のトークンと違ってサーバーには何も作らない(Cookie は端末の WebView の置き場にしかない)。端末をまたいだ共有もしない。
- 置き場はプラグインの `pluginId` と RASQ アカウントで名前を決める(iOS / macOS の `WKWebsiteDataStore(forIdentifier:)` の UUID、Android の Profile の名前)。
  プラグインを消したら、その置き場も消す。

- iOS / macOS: `WKWebsiteDataStore(forIdentifier:)`(iOS 17 / macOS 14 から)で RASQ アカウントごとに、埋め込みは `.nonPersistent()`。
  古い OS はアカウントごとに分けられないので 1 つにまとめ、設定に「ログインを消す」を置く。
- Android: アカウントごとの分け方は androidx.webkit の Profile(複数の置き場)で、使えない端末は 1 つ。埋め込みは `setAcceptThirdPartyCookies(false)` + 毎回消す。
- **推測**: `webview_flutter_wkwebview` / `webview_flutter_android` の今の版がこの置き場の指定を Dart から出しているかは未確認。無ければ `rasq/web_snapshot` と同じく、ネイティブの小さなチャンネルで作る。

---

## 4. 各段の口(SDK 側、`rasq-sdk-sample` の契約 v0.27)

`docs/slots.md` / `PROTOCOL.md` §4 / `CONTRACT.md` §8 / `schema/slots.json` / `schema/manifest.schema.json` / `schema/host-fn.schema.json` を直す。
文章とスキーマがずれたら、スキーマを先に直す(今の作法)。

### 4.1 新しいスロット `fab.action`(要望 1)

```json
"slots": ["fab.action"],
"actions": [
  { "id": "x-post", "label": "X に投稿", "icon": "edit_note", "scopes": ["home", "trend"] }
]
```

- `scopes` = 出してよい ＋ の場所(`home` / `trend` / `astell`。省略 = すべて)。
- **置き方は `placement: "manual"` 固定**(推奨、質問 Q5): 入れただけでは扇に出ない。並べ替えの FOW(`_FabEditor`)の下の列にプラグインのボタンが並び、
  ユーザーがドラッグで枠に入れたときだけ出る。7 つの上限は今のまま。
- 扇の中の id は今の `post` / `rasq` … と並ぶ `slot:<pluginId>:<actionId>`(ActionKey、`post.action` と同じ形)。設定 `appearance.fab` の `<scope>Slots` に入る。
- 見た目は `RasqActionCircle`(アイコン + 下に名前)。アイコンはプラグインの宣言、小さな印(パズルの形)を右下に付けて、プラグインのボタンだと分かるようにする。
- タップの割り当て(＋ を押したときのもの)には入れない(推奨。押し間違えで外のページが開くのを避ける)。
- `call("fab.action", {token, actionId, scope, account, postText?})`。`postText` はトレンドのときのハッシュタグ。戻り `{result?: {message?}}`。
- プラグインが消えた / 止められたボタンは、今の「アカウントが無い」と同じく薄く出し、押すと理由をスナックバーで出す。
- 必要な権限: `fow.widget`(UI を出すなら)。制限モードでも呼ばれる(ボタンを押すだけなので)。

### 4.2 段 A — `web.open` / `web.navigate` / `web.close`

| fn | args | 戻り |
|---|---|---|
| `web.open` | `{token, url, title?}` | `{surface}`(Web カラムの id) |
| `web.navigate` | `{surface, url}` | `{}` |
| `web.close` | `{surface}` | `{}` |

- `url` は `https` だけで、ホストがマニフェストの **`web.hosts`** に入っていること(`x.com` / `*.x.com` の形。`*` だけは段 A でも 1 段目で落とす)。外れたら `E01`。
- プラグインへ届くのは `call("web.event", {surface, type: "loaded" | "left" | "closed"})` だけ。
  `loaded` = 宣言したホストのページが読み終わった、`left` = 宣言の外へ移った、`closed` = ユーザーが閉じた。**URL・タイトル・中身は渡さない**(OAuth の戻りなどの URL にトークンが入るため)。
- 1 つのプラグインが同時に開ける Web カラムは 1 つ(2 つ目の `web.open` は前のを差し替える)。
- 制限モードでは閉じる(`url.open` と同じ)。

マニフェスト:

```json
"permissions": ["fow.widget", "web.open"],
"web": { "hosts": ["x.com"] }
```

### 4.3 段 B — 埋め込み `web.embed`(要望 4)

プラグインは**宣言だけ**する。取りに行くのも描くのもホスト(`post.transform` と同じく、表示のたびにプラグインを呼ばない)。

```json
"permissions": ["web.embed"],
"embeds": [
  { "match": ["https://x.com/*/status/*", "https://twitter.com/*/status/*"],
    "oembed": "https://publish.twitter.com/oembed",
    "params": { "omit_script": "1", "dnt": "true" },
    "frameHosts": ["platform.twitter.com", "syndication.twitter.com", "pbs.twimg.com", "video.twimg.com", "abs.twimg.com"] }
]
```

- **表示**: 投稿の本文の中に `match` に合う URL があれば、リンクのカードの代わりに、引用と同じ場所(`quote` タグの位置)に**埋め込みのカード**を出す。
  - **ユーザー決定(2026-11-21)**: 「スレッドか、止まったときに動かす」。
  - TL では、スクロールしている間は**動かないカード**(oEmbed の答えの `author_name` / `provider_name` と、X なら `html` の中の引用文の文字)をネイティブで描く。
    **スクロールが止まって**カードが画面に入っていたら(0.4 秒ほど待って)、その場で**動く埋め込み**(WebView)に変わる。押しても、すぐ動く埋め込みになる。
    同時に動かすのは画面の中の 2 つまで(**推測**: 数は第3回で測って決める)。画面の外へ出たらカードに戻す(作り直すときは oEmbed のキャッシュを使う)。
  - スレッドページ(投稿 1 つを開いたとき)は、最初から動く埋め込み。
  - 動く埋め込みに変わるとき、高さが変わってスクロールの位置がずれないよう、カードの高さを答えの `height`(あれば)で先に取っておく。
- **動く埋め込みの枠**:
  - §3.2 の**埋め込み用の置き場**(Cookie なし)。`loadHtmlString` で oEmbed の `html` を読み、元は RASQ が決めた空の場所(`https://embed.rasq.invalid/`)。
  - 読んでよいのは `frameHosts` と oEmbed の `html` にあるホストだけ。それ以外への読み込み・移動は止め、**埋め込みの中のリンクを押したら Web カラム**(宣言のホストなら)か外のブラウザで開く。
  - JavaScript のチャンネルは、ホストが入れた「高さを知らせる」1 本だけ(数字しか受けない)。高さは 120〜900 の間。
  - 音の出る自動再生はしない。
  - Web 版は `<iframe sandbox="allow-scripts allow-popups" srcdoc=…>`(`allow-same-origin` は付けない)。Linux / Windows は動かないカードだけ。
- **oEmbed を取りに行く**: 端末から直接(推奨、質問 Q6)。答えは端末に 1 日キャッシュ。`html` に `<script>` が入るのは `frameHosts` のものだけ許し、ほかは捨てる。
- **一緒に入れる公式の「埋め込み」プラグイン**(推奨、質問 Q7): X・YouTube・Bluesky(`embed.bsky.app`)・Mastodon(各サーバーの `/api/oembed`)の宣言だけを持つもの。
- 見守り(チャイルドセーフ)とセンシティブ: 投稿が CW / センシティブなら、埋め込みも同じく隠す。見守りの子の端末では動く埋め込みにしない(カードだけ)。

### 4.4 段 C — 読む `web.read` / `ocr`(要望 3)

| fn | args | 戻り | 権限 |
|---|---|---|---|
| `ocr.read` | `{media: {bytesB64, mimeType}, langs?}` | `{blocks: [{text, rect, confidence}], engine}` | `ocr` |
| `web.read` | `{surface, prompt, region?}` | `{text, blocks?}` | `web.read` |

- **`ocr.read`**: プラグインが**もう受け取っている画像**(`viewer.overlay` の画像、`composer.media` の添付など)の文字を、端末の中で読む。画像はどこにも送らない。
  - iOS / macOS = Apple Vision(`VNRecognizeTextRequest`、日本語は iOS 16 / macOS 13 から)。Android = ML Kit の文字認識 v2(日本語のモデル、質問 Q8)。Web / Linux / Windows は `E01`。
  - ネイティブのチャンネル `rasq/ocr`(新しい)。`rasq/web_snapshot` と同じ形で、撮った画像も読んだ文字も保存しない。
- **`web.read`**: Web カラムの画面を読む。**毎回ユーザーが許したときだけ**。
  1. プラグインが `web.read {surface, prompt}` を呼ぶ。
  2. ホストは Web カラムの下に帯「〇〇 がこの画面の文字を読みたがっています: 『prompt』 [読ませる] [断る]」を出す(D-552 の「この画面を探す」と同じく、範囲を囲んでもよい)。
  3. [読ませる] を押したら、ホストが**文字だけ**を返す。ページの文字は `PageTextItem`(JavaScript で読む文字と位置)、画像の中の文字は写し(`capturePageSnapshot`)に OCR を掛けたもの。**画像そのものは渡さない**。
  4. 読む前に、パスワード欄・`autocomplete` が `cc-*` / `one-time-code` の欄・`type=hidden` の中身は伏せる(文字では読まず、写しの上は塗りつぶす)。
  - 宣言の外のページ(`left` のあと)では断る。制限モードでは閉じる。
  - 断られたら `{ok:false, error:{code:"E01"}}`。何度も聞くプラグインは、帯に「このページでは聞かない」を出す。

### 4.5 段 D — 書き込む `web.fill`(**今回入れる**、ユーザー決定 2026-11-21)

Intent の無いサービスのためのもの。段 A〜C のあとの第6回で入れる。形:

- `web.fill {surface, fields: [{selector, value}]}` → `{filled: n}`(入った数だけ。ページの中身は返さない)。
- ホストの決まった小さなスクリプトが、`input` / `textarea` / `contenteditable` に値を入れ、`input` イベントを出すだけ。iOS / macOS は別の実行環境(`WKContentWorld`)で動かす。
- 断るもの: `type=password` / `hidden` / `file` の欄、`autocomplete` が `cc-*` / `one-time-code` / `current-password` / `new-password` の欄、`form` の送信、クリック。
- ユーザーはインストールのときに**ドメインごとに**許す(安全性のブロックで赤い行)。Web カラムの帯は「〇〇 がこのページに書き込めます」に変わる。
- 書き込んだ欄は一瞬だけ枠を光らせ、帯に「〇〇 が 2 つの欄に書き込みました」と出す(ユーザーが何が入ったかを見てから送信を押せるように)。
- 1 回の `web.fill` で入れられるのは 20 欄・合わせて 20,000 字まで。1 つのページで 1 秒に 1 回まで(超えたら `D01`)。
- 書き込む口を持つプラグインの Web カラムは、Cookie の分け方の設定に関係なく**プラグインごと**の置き場にする(ユーザー決定 2026-11-21、§3.3)。
- ストアを通さないもの: 自分の署名のサイドロードでも閉じる(**推測**: 審査の人の確認を通さずに書き込みを許さないため。開発中は debug ビルドの全権限で試す)。

### 4.6 権限の名前と、どこで閉じるか

| 権限 | 種類(`PermissionKind`) | 制限モード | Judge |
|---|---|---|---|
| `web.open` | 新しい種類 **`web`**(「Web ページ」) | 閉 | 1〜3 段目 |
| `web.embed` | `web` | 閉 | 1〜3 段目 |
| `web.read` | `web`(強い) | 閉 | **必ず 4 段目** |
| `web.fill` | `web`(強い) | 閉 | **必ず 4 段目** |
| `ocr` | `gpuMl`(端末の中のモデル) | 使える | 1〜3 段目 |

`web` の種類の説明文(案):「プラグインが RASQ の中で Web ページを開いたり、埋め込みを出したりします。ページはあなたのログインのまま開きますが、
『開く』『埋め込む』だけのプラグインはページの中身を読めません」。

---

## 5. 安全性のブロック・同意・審査(既存の作法に合わせる)

- **常設の安全性のブロック**(`SafetyBlock`、畳まない)に、`web.hosts` の一覧と段の強さを 1 行ずつ出す:
  「x.com — 開くだけ(中身は読めません)」/「x.com — 画面の文字を読む(毎回あなたが許したときだけ)」/「x.com — 入力欄に書き込む(送信はあなたが押します)」。
  強い 2 つは赤い文字(消す操作の色)。それぞれに `safety.permissions` の**用途の理由**を添える(無ければ 1 段目で `SAFETY_NO_REASON`)。
- **広がる更新**: `PluginScope` に `webHosts` と `embeds`(`match` と `frameHosts`)を足し、増えたら `wideningOver` で再確認(今の「最後に許した内容」と比べる作法のまま)。
- **Judge**(`~/dev/rasq-judge`、J-030〜):
  - 1 段目に足すコード: `WEB_HOSTS_MISSING`(`web.*` があるのに `web.hosts` が無い → 落とす)、`WEB_HOST_TOO_WIDE`(`*` や公開サフィックスだけ → 落とす)、
    `EMBED_FRAME_HOSTS_MISSING`(`web.embed` で `frameHosts` が無い → 落とす)、`WEB_STRONG_NEEDS_HUMAN`(`web.read` / `web.fill` → 確認、自動承認させない)。
  - 2 段目のモデルに `web.hosts` / `embeds` と用途の理由を見せる(「X の投稿用のリンクを開くだけなのに `web.read` を持つ」は釣り合わない、など)。
  - Judge の同梱のスキーマの写し(`judge/schema/manifest.schema.json`)も更新する。
- **ストアを通さないもの**: 制限モードは `web.*` を全部閉じる(`ocr` は端末の中だけなので開ける)。自分の署名のサイドロードは宣言どおり。

---

## 6. 回の分け方

| 回 | リポジトリ / ブランチ | 中身 | 番号 |
|---|---|---|---|
| 第1回 | `rasq-sdk-sample` / `claude/web-intent-ocr-embed` | 契約 v0.27: `fab.action`、`web.open` / `navigate` / `close` / `web.event`、`web.embed` と `embeds`、`ocr.read`、`web.read`(`web.fill` は名前の予約だけ、中身は第6回)、スキーマ・`validate.py`・`rasq check` の規則・`rasq-plugin-kit` の型、サンプル `rust/x-intent-sample`(Rust) | 契約 v0.27 |
| 第2回 | `rasq-client` / `claude/plugin-fab-web-column` | FAB のプラグインのボタン、Web カラム(`web_column.dart` に切り出し)、Cookie の置き場、`PermissionKind.web` と安全性のブロック・`PluginScope` の広がり、ホスト関数の門(フル / 制限)。サンプルで §2.1 が通るまで | D-633〜D-636 |
| 第3回 | `rasq-client` / `claude/plugin-embeds` | 埋め込み: 動かないカード → 動く埋め込み、埋め込み用の置き場、Web 版の iframe、キャッシュ、公式の「埋め込み」プラグイン | D-637〜D-639 |
| 第4回 | `rasq-client` / `claude/plugin-ocr` | `rasq/ocr`(Vision / ML Kit)、`ocr.read`、`web.read` の帯と伏せる処理 | D-640〜D-641 |
| 第5回 | `rasq-judge` / `claude/web-permissions-review` | Judge の 1・2 段目の規則(`web.*` / `embeds`、`web.read` / `web.fill` は自動承認させない)、同梱のスキーマの写し | J-030 |
| 第6回 | `rasq-sdk-sample` と `rasq-client` / `claude/plugin-web-fill` | 段 D `web.fill`(契約 v0.28、ホストの書き込みのスクリプト、断る欄、帯と光らせる表示、ドメインごとの同意) | 契約 v0.28、D-642〜D-643 |
| 規約 | `rasq-client` / `claude/legal-plugin-web`(§1.1 の確認のあと) | 開発者条件 第3条 6・7 項、ストア条件 第6条、5 言語、申し立てのフォーム(Central、番号は S- の空きから)、Obsidian「RASQ/規約設計」へ写す | D-644 |

- 第1回が先(契約が決まらないと client の口が書けない)。第2〜4回と第6回は順に(同じ `slot_plugins.dart` と安全性のブロックを触るので並べない)。第5回の Judge は第1回のあとならいつでも。
- **ストアで `web.*` のプラグインを配るのは、規約の回が入ってから**。それまでは同梱のもの・自分の署名のサイドロードで試す。
- 各回の確かめ方: 触ったところのテストだけ `--concurrency=1` で、最後に全部(空きが 7GiB 前後なので Flutter のテストも cargo も 1 つずつ)。push はユーザー。
- 文言は 5 言語(ja / en / ko / zh / zh_Hant)。`dart run tool/l10n_merge.dart && flutter gen-l10n`。

### 各回でやること(主な触るところ)

**第1回(SDK)**
- `schema/slots.json`: `fab.action`(ティア `action`、必須 `[]`、任意 `fow.widget` / `web.open` / `web.read` / `web.fill`)を `stable` で。
- `schema/manifest.schema.json`: `web.hosts`、`embeds[]`、`actions[].scopes`、`fab.action` の `placement` は `manual` だけ。
- `PROTOCOL.md` §4 の表、§6.1 の制限モードの表、`CONTRACT.md` §8 の語彙、`docs/slots.md` に §2.14 `fab.action`・§2.15 Web と埋め込み・§2.16 OCR。
- `docs/host-functions.md` に `web.*` の例と、伏せる欄の一覧。
- `rust/x-intent-sample`: §2.1 の流れ(FAB → Web カラム → FOW で入力 → Intent で開き直す)。

**第2回(client)**
- `create_fow.dart`: `createActionInfo` / `createActionPalette` / `runCreateAction` が `slot:` の id を読む。`_FabEditor` の下の列にプラグインのボタンの節。
- `lib/features/web/web_column.dart`(新)と、`sns_discover_screen.dart` の `_InAppDiscoverBrowser` をそれに寄せる。
- `slot_plugins.dart` と `packages/plugin_runtime`(`host_environment.dart` / `wasm_plugin_worker_web.dart`)に `web.*` の門。`sideload_trust.dart` の表に `web.*`。
- `store_models.dart` の `PermissionKind.web`、`SafetyBlock` / `plugin_scope.dart` に `webHosts`。
- iOS / macOS / Android のネイティブ: Cookie の置き場(要るなら)。

**第3回(client)**
- 投稿の本文の URL → 埋め込みの宣言との突き合わせ(`post_tile` の引用の位置)。動かないカード、動く埋め込み(`lib/features/web/embed_frame.dart`)。

**第4回(client)**
- `ios/Runner/AppDelegate.swift` / `macos/Runner/MainFlutterWindow.swift` に Vision、Android に ML Kit(`OcrBridge.kt`)。`lib/features/web/ocr.dart`。
- `web.read` の帯、伏せる処理(写しの塗りつぶしは `web_snapshot.dart` に足す)。

**第5回(Judge)**
- `judge/plugin_audit.py` / `plugin_triage.py` とテスト、`judge/schema/manifest.schema.json`。

**第6回(書き込む口)**
- SDK: `web.fill` を予約から `stable` に、断る欄の一覧、上限。client: ホストのスクリプト(iOS / macOS は `WKContentWorld`)、帯、ドメインごとの同意(`PluginScope` に `fillHosts`)。

**規約の回**
- `assets/legal/rasq.developer.md` / `rasq.store.md` と各言語(`tool/legal/build_legal.py`)、`assets/settings/about.devterms.rrl.json`。申し立てのフォーム。

---

## 7. 推測した点・確かめていない点

1. X の Intent の URL(`x.com/intent/post`)と oEmbed の引数(`omit_script` / `dnt`)、X の規約の「自動の操作の禁止」の書き方は、2026-11 時点の公式の文書を第1回の前に読み直す。
2. `webview_flutter` の今の版で、Cookie の置き場(iOS の `forIdentifier`、Android の Profile)を Dart から指定できるか。無ければネイティブで作る。
3. Android の WebView は、別の実行環境(isolated world)を持たないので、段 D ではページのスクリプトと同じ場所で値を入れることになる(読む口は出さないので、漏れる向きは無い)。
4. TL に動く埋め込みを並べると重い(プラットフォームの View を何枚も出す)。同時に動かすのは 2 つまで、画面の外に出たら動かないカードに戻す、を第3回で測ってから決める。
5. ML Kit の日本語モデルの大きさ(同梱すると数 MB 増える)。
6. 規約の文の案(§1)は、専門家のレビューを通していない(まだ一度も受けていない)。

---

## 8. ユーザーへの質問

### 決まったこと(2026-11-21)

| # | 質問 | 答え |
|---|---|---|
| Q1 | 書き込む口(段 D `web.fill`)を今回入れるか | **入れる**(第6回) |
| Q2 | 規約の建て付け | 方向は「義務と差し止めを足す」。**今は直さず、要る確認を書く**(§1.1)。有料の弁護士への相談はなるべく避ける |
| Q3 | Web カラムのログイン(Cookie)の置き場 | **セーフモードではプラグインごと、それ以外は設定で変えられる**(§3.2)。セーフモードは「機能ごとにトークンを発行する」作りの延長(§3.3) |
| Q4 | TL の埋め込み | **スレッドページか、スクロールが止まったときに動かす**(§4.3) |
| Q-a | 「機能ごとに発行するモード」はどれか | **通知専用のアクセストークンの配下トークン**(D-239 / S-014)。§3.3 |
| Q-b | 読む口・書き込む口を持つプラグインは、いつもプラグインごとのログインにするか | **する** |
| Q-c | ログインの分け方の設定の既定 | **RASQ アカウントごと** |
| Q-d | 前回の法務レビューの出どころ | **まだ受けていない**(§1.1 は無料の確かめ方で進める) |

### まだ答えをもらっていないこと

| # | 質問 | 推奨 |
|---|---|---|
| Q5 | FAB のプラグインのボタン | **自分で足すまで出さない**(入れたら空き枠に自動で入る、ではなく) |
| Q6 | oEmbed を取りに行くところ | **端末から直接**(Central で中継してキャッシュ、ではなく) |
| Q7 | 公式の「埋め込み」プラグイン(X・YouTube・Bluesky・Mastodon)をアプリに同梱するか | 同梱する |
| Q8 | Android の OCR のモデル | **アプリに同梱**(オフラインで動く。ほか: Google Play 開発者サービスから後で入れる) |
| Q9 | 申し立てのフォームの置き場 | Central の Web ページ(誰でも出せる)→ Judge のコンソールの列 |

---

## 9. 実装の進み(2026-11-22 の夜間)

| 回 | どこ | MR | 状態 |
|---|---|---|---|
| 第1回 SDK 契約 v0.27 | rasq-sdk-sample `claude/web-intent-ocr-embed` | !35 | マージ済み |
| 第6回 SDK 契約 v0.28(`web.fill`) | rasq-sdk-sample `claude/web-fill` | !36 | マージ済み |
| 契約の直し(`web.fill` も受付 → 後から答え) | rasq-sdk-sample `claude/web-fill-async` | !37 | CI 待ち(自動マージ) |
| 第2回 FAB・Web カラム・ログインの置き場・安全性のブロック(D-633〜D-636) | rasq-client `claude/plugin-fab-web-column` | !193 | CI 待ち(自動マージ) |
| 第3回 埋め込み(D-637〜D-639) | rasq-client `claude/plugin-embeds`(第2回の上) | !194 | CI 待ち(自動マージ) |
| 第4回 OCR・読む帯(D-640・D-641) | rasq-client `claude/plugin-ocr`(第3回の上) | — | 第6回と一緒に出す |
| 第6回 書き込む口(D-642) | rasq-client `claude/plugin-web-fill`(第4回の上) | — | 全テストの後に出す |
| 第5回 Judge(J-030) | rasq-judge `claude/web-permissions-review` | !19 | **Judge は CI が動かないので、手でマージが要る** |
| 規約の回 | — | — | §1.1 の確認のあと(未着手) |

設計から変えたところ・残り:

1. **`web.read` / `ocr.read` / `web.fill` は「受け付けて `requestId` → 答えは後から call」**にした(host-fn v1 は同期なので、利用者の「読ませる」や端末の読み取り、ページの中の書き込みを待って返せない)。
2. 埋め込みの公式の宣言(X・YouTube・Bluesky)は、wasm の「埋め込み」プラグインではなく**アプリに同梱した宣言**にした(設定「Web ページのログイン」の「公式の埋め込み」でオフにできる)。Mastodon はサーバーごとに口が違うのでまだ。
3. **Android**: ログインの置き場は分けない(帯に「この端末では分けられません」)、OCR は `E01`。どちらも Android のビルドをここで確かめられないので後の回。
4. 書き込みのスクリプトは別の実行環境(`WKContentWorld`)ではなく、ページと同じところで動く(webview_flutter に口が無い)。読む口は出していないので、漏れる向きは無い。
5. ストアの目次の `webHosts`(安全性のブロックの「Web カラムで開くドメイン」の行)は Central がまだ出さない(S- の空きで)。
6. **実機は未確認**: iOS / macOS の置き場の差し込み(swizzle)、埋め込み、OCR、書き込み。macOS の素の WebKit / Vision では確かめた。
