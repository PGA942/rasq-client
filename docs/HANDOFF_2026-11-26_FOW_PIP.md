# Claude への引き継ぎ　FOW・端末の設定解説・RAi

作業ブランチは `codex/reaction-fow-native-pip`。11 月 26 日のメニュー改善と元投稿の修正を含むクライアントから分岐した。次の作業は、下記の設定への入口追加と RAi の操作説明の更新。ExEdit は今回の対象外。

## 実装した操作

- 投稿のリアクションとコンポーザーの絵文字の長押しで、共通の `fow.emoji` が簡易表示になる。そのアカウントで使える予測とプリセットをそれぞれ最大 9 個表示する。見出しと検索を省き、指を候補上で離すと選択、ボタンから遠い側の余白で離すと同じ幅のまま通常表示に展開する。展開にはタップ操作もある。
- 第 3 カラムの歯車、コンポーザーの選択ボタンと MFM、投稿アクションのパネルにボタンとの接続・スクロール・リサイズの修正が入った。コンポーザーのツールバーから開くものは入力面に重なる。確認時は上付き・下付きと、ソフトキーボードが出た状態を見比べる。
- iOS と Android の動画用 PiP は `rasq/native_pip` を経由する。投稿の動画と設定解説で共有する。端末の設定解説は「設定 → 通知」、iPhone／iPad の Safari 拡張は「設定 → プラグイン」にある。解説にはSafari では提供された iPad 画面収録から切り出した設定項目を、通知では手順図を使った。いずれも日本語字幕付きの動画と、表示言語に応じたテキストを同梱している。Safari は対応 OS で拡張設定を開く。旧 OS は画面内の手順で案内する。

### 確認済みの実機操作

- POCO で通知設定を前面にした状態で、ユーザーが小窓内の動画の進行を確認。Android のタスク一覧でも、端末設定が前面で RASQ の動画タスクが `pinned` だった。
- WeatherPad（iPad Air 第 5 世代）でも、Safari 拡張ガイドから開始した小窓が設定アプリ上で再生を続けた。さらに投稿の長押しから、指を余白で離すと同じ幅で検索パネルに広がることを実機確認した。
- 上下反転で接続を失う問題は、画面端のボタンとパネル中央の見出しが横にずれる配置で再現した。ボタンに向かう縦ドラッグは同じカラムなら接続と幅を保持し、外側へのドラッグは従来どおり外れる。WeatherPad で上下とも接続と幅を維持できることを確認した。その後の調整では逆付きの継ぎ目を曲線で描き、別カラムにいる間は元のボタンに丸印を残す。元カラムに戻ると保存していたボタン、幅、上付き・下付きが復元される。これらはオーバーレイの回帰テストにも含まれる。

## 設定画面に入口を追加できる項目

`lib/features/settings/settings_sections.dart`、`settings_screen.dart`、`lib/app/router.dart`、`assets/settings/*.rrl.json` の項目を、機能側の書き込みと照合した。下表は同じ値を再起動後も使うもの。優先度は提案で、上から実装できる。

|優先|現在変更できる場所・保存値|設定での入口案と完了条件|
|---|---|---|
|高|第 3 カラムの歯車。`lib/shell/third_column.dart` の `thirdColumnEmptyChoicesOf`、`thirdColumn.v1` の `empty` に search / notifications / none|「カラム」に共通の選択肢を追加。通知を選び、タブレットの空カラムと歯車の選択状態に反映されることを確認する。|
|高|投稿詳細の返信欄。`features/post/post_detail_screen.dart` と `features/profile/rasq_post_screen.dart`。共有の `threadReplies.v1.order` と、SNS 用の `mode`・RASQ 用の `rasqMode`|「投稿の表示」に並び順・最初に表示する種類を追加。別の投稿で反映を確認する。Misskey 固有のリアクション欄や RASQ 用のモードは既存の対応判定を使う。|
|高|RAi に渡す各アクションの長押し。`features/rai/rai_redirect.dart` の `editRaiRedirect`。アクション別の `rai.redirect.actions` に model / submit|「RAi」に現在使えるアクションと設定値を表示し、同じ編集処理を呼ぶ。モデル切替と自動送信は個別に保存し、編集をキャンセルしても送信されないことを確認する。|
|中|ユーザーページのタブ設定。`features/users/user_tab_view.dart` の `UserTabView`。タブ単位の `userPageTabs.v1` に並び順、固定・リノート・引用の表示など|「プロフィール表示」で同じタブ別の既定値にアクセスできるようにする。二人のプロフィールで共有されること、既定に戻すとタブの保存値が消えることを検証する。検索文字列は一時値。|
|中|ホーム見出し端の折り畳み。`features/home/home_header.dart` の `home.header.v1.collapsed`|「ホームの表示」から開閉または復元できるようにする。ホームに戻った直後の表示と一致させる。|
|低|「投稿を画像に」のスタイル。`features/compose/post_image_fow.dart` の `postImage.style.v1`|画像保存設定に既定スタイルの入口を追加する候補。次に開いたプレビューに反映することを確認する。|
|低|音声ビジュアライザーのスタイル・配色。`features/media/audio_visualizer_fow.dart` の `editor.audioVisualizer.v1`|メディア設定に既定値の編集またはリセットを追加する候補。既存データの背景素材を保ったまま配色だけ変更できることを確認する。|

パスの `features/` は `lib/` 配下。プラグインが動的に返す項目とサーバー権限ごとの項目は、組み込み設定とは別に、実際にプラグインとアカウントを有効にして棚卸しする必要がある。

## RAi の説明で補う箇所

基準データは `assets/rai/functions.jsonl`（210 件）、`operations.jsonl`（206 件）、`eval.jsonl`（424 件）。関数の行先だけでなく、操作手順の文言、実際に存在するラベル、画面を開くための条件を突き合わせた。操作レコードが既にある項目は同じ ID を更新すると既存の参照を維持できる。

|優先|該当 ID または入口|不足と評価例|
|---|---|---|
|高|react.pick / react-pick|現在の案内は「長押しして探して押す」。候補で指を離して送る、反対側の余白で離して検索を出す、プリセットを設定から変える、を分ける。「送らずに絵文字を検索したい」で展開を案内する。|
|高|media.pip / viewer-pip|小窓を開いた後にビューワー下段で速度を変える案内になっている。速度設定は移行前に案内し、モバイルの OS 小窓、デスクトップの小窓、OS が開始を許可しない場合を分岐する。「通知設定を見ながら動画を見たい」を手順動画にも結び付ける。|
|高|Safari 拡張 / 通知の表示スタイル|対応する設定ガイドへ誘導する操作を追加。`/settings/system-guide/ios-safari`、`ios-notifications`、`android-notifications` は同じ親パス。「Safari の RASQ 拡張を有効にしたい」「通知をバナーにしたい」で適切な端末の手順を案内する。端末設定の変更はユーザーが行う。|
|高|settings.thirdColumn / third-column|現在は「検索 / 表示しない」の二択。実装には「通知」もある。現在の入口は大画面の右カラムの歯車。設定画面に入口を加える場合は実際のルートとターゲットも更新する。|
|中|thread.sort / thread-sort|長押し先を引用欄だけとして案内している。対応する種類の選択と、全スレッドで共有する並び順を説明する。「返信をリアクション数で並べる」は短押し、「引用に切り替える」は長押し。|
|中|元のサーバーで読む|`features/post/post_detail_screen.dart` の `post.readOnOrigin`。リモート投稿でだけ出る。該当サーバーのアカウントを使う場合と外部で読む場合を説明し、「元SNSの投稿を探す」で投稿詳細に誘導する。|
|中|閲覧注意の端末内判定 / アプリアイコン|既存の settings.safety は広い説明。自動判定のオン・オフと手動の閲覧注意を異なる質問として評価する。アイコンは `features/settings/launcher_icon.dart` と現在の設定項目を参照し、「ホーム画面のアイコンを替える」でプロフィール編集に飛ばないことを検証する。|
|中|iOS の画面収録と ASTell|「自分の画面を録画して下書きに付けたい」と「画面を配信したい」を別手順にする。コントロールセンターでの開始、写真の許可、ASTell 配信サーバーの有無を各手順で扱う。|

### 更新後の確認

1. 日本語の質問を各ケース少なくとも 1 件 `eval.jsonl` に追加する。既存の操作 ID を参照する箇所と子ども用モードの除外条件を確認する。
2. 新しい設定の行、直接操作するボタン、RAi の案内先の三つが同じ値を参照することをウィジェットテストで確かめる。設定を二重に保存しない。
3. 実機では長押しの選択と展開、投稿ボタンからのスライダー、第 3 カラム、コンポーザーへの重なりを確認する。PiP は設定アプリを前面にした状態で映像が進むかと、小窓を閉じた後に再度開けるかを見る。

端末仕様の参照先は [Apple の PiP](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-in-a-custom-player)、[Android の PiP](https://developer.android.com/develop/ui/views/picture-in-picture)、[iPhone の通知設定](https://support.apple.com/ja-jp/guide/iphone/iph7c3d96bab/ios)、[Android の通知設定](https://support.google.com/android/answer/9079661?hl=ja)。
