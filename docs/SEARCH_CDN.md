# 検索 / トレンドの CDN の取り決め(RASQ Search CDN v1)

D-619 / D-620(`docs/SETTINGS_ROUNDS_2026-11-19.md` の第4回)。ダミーのサーバーは `rasq-search-cdn`(手元のリポジトリ、`~/dev/rasq-search-cdn`)。

## 0. ねらい

- 検索とトレンドの読み出しを、各 SNS のサーバーへ直接ではなく **CDN(キャッシュネットワーク)** から読めるようにする。
  同じ語の検索・トレンドを多くの端末が引いても、SNS のサーバーへは CDN が 1 回だけ取りに行く。
- ふつうの検索・トレンドは **その SNS の API と同じ形**のまま通す(アプリの SNS プラグインがそのまま読める。取り決めを増やさない)。
- **メディアで探す**(画像 / 音声 / 動画を手がかりに、似た投稿を探す)は SNS の API の形では表せないので、**拡張の口**を足す。
  CDN はその口を持っているかを宣言し、アプリは宣言されているときだけ使う。
- CDN は**誰が探したかを知らない**作りにする: 認証の情報を受け取らない・上流へ送らない。

## 1. 宣言(discovery)

`GET {CDN}/.well-known/rasq-search-cdn` → `200 application/json`

```jsonc
{
  "protocol": "rasq-search-cdn/1",
  "name": "RASQ Search CDN (dummy)",
  // 通す SNS と、その中の口(下の §2)。hosts は通すサーバー("*" = どこでも)。
  "sns": [
    {"kind": "misskey", "hosts": ["*"]},
    {"kind": "mastodon", "hosts": ["*"]}
  ],
  // 拡張: メディアで探す(§3)。無ければメディアの口は無い(アプリは + を出さない)。
  "media": {
    "endpoint": "/rasq/v1/media-search",
    "types": [
      {"type": "image", "accept": ["image/*"], "maxBytes": 5242880},
      {"type": "audio", "accept": ["audio/*"], "maxBytes": 5242880},
      {"type": "video", "accept": ["video/*"], "maxBytes": 5242880}
    ],
    // 端末で作った特徴量(ベクトル)も受けるか。受けるなら次元とモデルの名前(同じモデルで作ったものだけ比べる)。
    "embedding": {"model": "dummy-histogram-16", "dimensions": 16}
  },
  "ttlSeconds": 60
}
```

- `protocol` の大きい方の数字が違えば、アプリは使わない(知らない取り決め)。
- `media.types[].type` は `image` / `audio` / `video` のほか、**拡張の種類**(例 `x-sketch`)も書ける。アプリは知らない種類を、
  同じ名前の種類を持つプラグイン(§4)があるときだけ出す。

## 2. ふつうの検索・トレンド(SNS と同じ形)

`{CDN}/{kind}/{host}/{SNS の API の路}` に、その SNS の API と**同じメソッド・同じ本文**で送ると、**同じ形の応答**が返る。

| kind | 通す口(ほかは `404`) |
|---|---|
| `misskey` | `POST api/notes/search`・`POST api/notes/search-by-tag`・`POST api/hashtags/trend`・`POST api/users/search` |
| `mastodon` | `GET api/v2/search`・`GET api/v1/trends/tags`・`GET api/v1/timelines/tag/{tag}` |

- CDN は**公開の(認証の要らない)応答だけ**を扱う。`Authorization` / `Cookie` ヘッダーと、Misskey の本文の `i` は**捨ててから**上流へ送る
  (アプリも送らない)。認証が要る口(フォロー中だけの検索など)は通さない。
- キャッシュの鍵は `メソッド + 路 + 並べ替えた問い合わせ + 本文`。有効期間は宣言の `ttlSeconds`。
- 上流の誤りは、上流の状態の番号と本文をそのまま返す(`502` は上流に繋がらないとき)。
- `host` は名前だけ(ポート・IP・`localhost` は `400`)。

## 3. メディアで探す(拡張)

`POST {CDN}{media.endpoint}`(既定 `/rasq/v1/media-search`)、`Content-Type: application/json`

```jsonc
{
  "type": "image",                 // 宣言にある種類
  "data": "<base64>",              // ファイルそのもの(maxBytes まで) …… data か embedding のどちらか
  "embedding": [0.1, 0.2],         // 端末で作った特徴量(宣言の embedding.dimensions と同じ長さ)
  "model": "dummy-histogram-16",   // embedding を送るときは必須(宣言と同じでなければ 400)
  "text": "夕焼け",                 // 一緒に探す語(任意)
  "sns": [{"kind": "misskey", "host": "misskey.example"}],  // 探す範囲(任意。無ければ CDN が持つ全部)
  "limit": 20                      // 1〜50
}
```

→ `200`

```jsonc
{
  "model": "dummy-histogram-16",
  "items": [
    {
      // どの投稿か。アプリはこれを手がかりに、その SNS の API で投稿を引く(引けなければ preview を出す)。
      "ref": {"kind": "misskey", "host": "misskey.example", "id": "9abc", "url": "https://misskey.example/notes/9abc"},
      "score": 0.93,               // 0〜1、大きいほど似ている
      "media": {"type": "image", "url": "https://…/a.webp", "thumbnailUrl": "https://…/a-thumb.webp"},
      // 投稿の短い写し(任意。SNS の形にはしない)。
      "preview": {"text": "夕焼けがきれい", "author": {"handle": "taro", "displayName": "たろう", "avatarUrl": null}, "createdAt": "2026-11-19T09:00:00Z"}
    }
  ]
}
```

- 誤り: `400`(種類が無い / 大きすぎる / data も embedding も無い / モデルが違う)、`413`(maxBytes 超え)、`404`(拡張が無い)。
- 結果は投稿そのものではなく**手がかり**(`ref`)を返す。SNS の投稿の形は CDN が作り直さない。
- CDN は受け取ったファイルを**残さない**(特徴量を作ったら捨てる)。端末で特徴量を作れば、ファイルは CDN へ出ない(§4)。

## 4. アプリ側(rasq-client D-620)

- 設定「キャッシュネットワークの設定」(`/settings/search-cdn`): CDN の URL、宣言の様子(名前・取り決め・メディアの種類)、
  `search.media` のプラグインの有効 / 無効。
- 宣言に `media` があれば、検索欄の右に **+**。押すとフッターの上に**添付するメディアの種類を選ぶ FOW**(宣言の種類 + プラグインの種類)。
  選んだらファイルを選び、**検索欄が広がって添付の行**(名前・種類・外す ×)が付く。語と一緒にも、添付だけでも探せる。
- 結果の画面: 似ている順。サムネイル・写し・作者・どの SNS か。押すと元の投稿(`ref.url`)を開く。
- **プラグイン**(スロット `search.media`、wasm):
  - `search.media.types` → `[{"type": "x-sketch", "label": "手描き", "accept": ["image/png"]}]`: 足す種類(宣言に同じ `type` があるときだけ出す)。
  - `search.media.prepare` `{type, name, mime, data}` → `{"embedding": [...], "model": "…"}` か `{"data": "<base64>"}`:
    送る前に端末で整える(特徴量にすればファイルは CDN へ出ない)。返さなければ、ファイルをそのまま送る。
  - 有効 / 無効は設定の CDN の画面(設定の領域 `search.cdn`)。
