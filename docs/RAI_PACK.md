# RAi のパック (D-916)

3D で出ている RAi のモデル・動き・位置・明かり・出来事ごとの動き / 音 / 表情・まわりに置く物を差し替える。
RAi のサイドバー →「3D の RAi のパック」で読み込む / 選ぶ / 消す。2D の RAi(モーションの抑制・3D が使えない端末)には効かない。

## ファイル

zip(拡張子 `.raipack` か `.zip`)。いちばん上(またはひとつ下のフォルダ)に `rai-pack.json`。
zip 64MB・展開後 128MB・256 ファイルまで。パスに `..` / 絶対パスは使えない。モデルは `.glb`、音は mp3 / m4a / aac / wav / ogg。

## rai-pack.json

```json
{
  "format": 1,
  "name": "見本のパック",
  "author": "作った人",
  "model": "model.glb",
  "transform": { "normalize": true, "scale": 1, "offset": [0, 0, 0], "yaw": 0 },
  "camera": { "fov": 28, "position": [0, 0.6, 3.2], "target": [0, 0.5, 0] },
  "lights": { "ambient": 1.4, "key": 1.8, "fill": 0.9, "rim": 1.0 },
  "screen": "Screen",
  "keepMaterials": false,
  "pauseWhileThinking": true,
  "volume": 1,
  "clips": { "idle": "Idle", "run": "Walk", "run_start": "WalkStart" },
  "events": {
    "open": { "clip": "Wave", "sound": "hello.mp3" },
    "answer": { "face": 3, "sound": "pop.wav", "chance": 0.5 },
    "error": { "clip": "Fall", "chance": 0.1 }
  },
  "objects": [
    { "model": "desk.glb", "position": [0, -0.5, -0.4], "rotation": [0, 0, 0], "size": 0.6, "attach": "stage" },
    { "rrl": { "t": "Text", "p": { "text": "!" } }, "position": [0.4, -0.5], "box": [0.3, 0.3], "behind": false }
  ]
}
```

| キー | 意味(無ければ) |
|---|---|
| `format` | 必ず `1` |
| `name` | 一覧に出す名前(必須) |
| `model` | RAi の代わりの glb(いつもの RAi のまま、動き・音・物だけ変える) |
| `transform.normalize` | 高さを 1 にそろえる(true) |
| `transform.scale` / `offset` / `yaw` | 大きさ(1)/ ずれ(RAi の高さ = 1、[x, y, z])/ 向き(度、0) |
| `camera` | 待機の小さい RAi のカメラ。空間の RAi は画面に合わせるので使わない |
| `lights` | 明かりの強さ |
| `screen` | 表情を貼るメッシュ / 材質の名前(`Screen`)。`null` で表情を貼らない |
| `keepMaterials` | 金属感を下げる調整をしない(false) |
| `pauseWhileThinking` | 考えているあいだ動きを止める(true) |
| `volume` | 音の大きさ 0〜1(1) |
| `clips` | RASQ のクリップ名 → パックのクリップ名 |
| `events` | 出来事ごとの動き(`clip`、1 回だけ)・表情(`face`、表情シートの枠番号)・音(`sound`)・起きる割合(`chance`、0〜1) |
| `objects` | まわりの物(32 個まで) |

### RASQ が使うクリップ名

`idle` / `run_start` / `run` / `run_stop` / `run_start_short` / `run_short` / `run_stop_short`、それぞれに腕の `_armL` / `_armR`(指差し)、`accident`。
パックに無い名前は、`clips` の割り当て → そのままの名前 → 腕の付かない名前 → 近い動き(`run_short` → `run` など)→ `idle` の順に探す。
本体の向きと移動はアプリが動かすので、クリップはその場で作る(in-place)。

### 出来事(`events` のキー)

| キー | いつ |
|---|---|
| `open` | 吹き出しが出た |
| `appear` | FOW が出た |
| `thinking` | 考え始めた |
| `answer` | 返事が出た |
| `error` | 失敗の返事(パックが無ければ 5% で `accident`) |
| `moveStart` / `arrive` | 移動を始めた / 着いた |

### まわりの物(`objects`)

- 3D(`model`): `position`(RAi の高さ = 1)・`rotation`(度)・`size`(高さ、無ければモデルのまま)・`attach`
  (`stage` = RAi の位置に付いて回るが向きは変えない / `body` = RAi と一緒に回る / `world` = 空間の決まった位置)・`clip`(繰り返すクリップ、無ければ最初のクリップ)。
- RRL(`rrl`): 画面の RAi のまわりに描く。`position` は RAi の中心からのずれ [x, y](RAi の見かけの高さ = 1、y は下が正)、`box` は枠の大きさ、
  `behind` で RAi の後ろ(true)/ 前。画像は `data:` だけ読む(外へ通信しない)。
