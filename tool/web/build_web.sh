#!/usr/bin/env bash
# Web クライアントを、Central の `/app/` で配る形に作る (D-456 / rasq-central S-092)。
#
#   RASQ_CENTRAL_URL=https://central.example ORGATE_BASE_URL=https://orgate.example tool/web/build_web.sh [追加の flutter の引数…]
#
# - `flutter build web --release --base-href /app/`。出力は build/web。それを Central の `CENTRAL_WEB_APP_DIR` に置く
#   (compose ならボリュームでマウント)。Central は `/app/` の下の無いパス(アプリの中の場所)を index.html に落とす。
# - 接続先は env から `--dart-define` で焼き込む(空なら渡さない = 設定画面の「接続先」/ ORGATE の流用)。
#   RASQ_CENTRAL_URL / ORGATE_BASE_URL / RASQ_WEB_APP_URL(Web 版の専用ホスト、D-871)/ RASQ_ML_BASE_URL / RASQ_ADSENSE_CLIENT / RASQ_ADSENSE_SLOT。
# - 専用ホスト(rasq-central S-152 の CENTRAL_WEB_APP_URL)で配るときは BASE_HREF=/ と RASQ_WEB_APP_URL=https://apps.<domain>。
# - BASE_HREF で `/app/` 以外にもできる(先頭と末尾の `/` が要る)。Central は `/app/` 固定なので、ふだんは変えない。
# - 作ったあと、大きいテキストと wasm(.js / .mjs / .wasm / .json / .otf / .ttf など 1 KiB 以上)の隣に、前もって圧縮した
#   `.gz`(と brotli があれば `.br`)を置く (D-860)。Central は Accept-Encoding が受ければそちらを返す(rasq-central S-151)。
#   main.dart.js は 20 MB 近くあり、圧縮なしでは iPad の Safari が読み込み終える前に落ちることがあった。PRECOMPRESS=0 で作らない。
# - このブランチは RASQ_ULTRA_LOW_RESOURCE=true (既定) で極低リソース版を作る。通常版は false を渡す。
# - 開発用の http の Central を指すときは、ブラウザの安全なコンテキストの制限(localStorage へ逃がす保存、D-295)に注意。
set -euo pipefail

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
BASE_HREF="${BASE_HREF:-/app/}"
case "$BASE_HREF" in
  /*/ | /) ;;
  *) echo "BASE_HREF は / で始まり / で終わる形に(今: $BASE_HREF)" >&2; exit 1 ;;
esac

ultra_low_resource="${RASQ_ULTRA_LOW_RESOURCE:-true}"
case "$ultra_low_resource" in
  true | false) ;;
  *) echo "RASQ_ULTRA_LOW_RESOURCE は true または false を指定してください" >&2; exit 1 ;;
esac
defines=()
for k in RASQ_CENTRAL_URL ORGATE_BASE_URL RASQ_WEB_APP_URL RASQ_ML_BASE_URL RASQ_ADSENSE_CLIENT RASQ_ADSENSE_SLOT; do
  v="${!k:-}"
  if [ -n "$v" ]; then defines+=("--dart-define=$k=$v"); fi
done

cd "$HERE"
flutter build web --release --base-href "$BASE_HREF" ${defines[@]+"${defines[@]}"} "$@" "--dart-define=RASQ_ULTRA_LOW_RESOURCE=$ultra_low_resource"

if [ "$ultra_low_resource" = true ]; then
  # RAi 3D 用のスクリプトをブラウザが起動時に読まないようにする。
  sed '/<script src="vendor\/flutter_angle\/gles_bindings.js"><\/script>/d' build/web/index.html > build/web/index.html.tmp
  mv build/web/index.html.tmp build/web/index.html
fi

if [ "${PRECOMPRESS:-1}" != 0 ]; then
  has_brotli=0
  command -v brotli >/dev/null 2>&1 && has_brotli=1
  [ "$has_brotli" = 1 ] || echo "brotli が無いので .gz だけ作ります(brew install brotli / apt install brotli で .br も)" >&2
  find build/web -type f -size +1k \( -name '*.js' -o -name '*.mjs' -o -name '*.wasm' -o -name '*.json' -o -name '*.otf' -o -name '*.ttf' -o -name '*.html' -o -name '*.css' -o -name '*.svg' -o -name '*.bin' \) -print0 |
    while IFS= read -r -d '' f; do
      gzip -9 -k -f -n "$f"
      if [ "$has_brotli" = 1 ]; then brotli -q 11 -k -f "$f"; fi
      # gzip / brotli は元の更新時刻を写すが、秒やマイクロ秒に丸めるので元より「古く」なる。Central(S-151)は元より古い
      # 圧縮を使わないので、作ったものの時刻を今にする(D-869)。
      touch "$f.gz"
      if [ "$has_brotli" = 1 ]; then touch "$f.br"; fi
    done
fi
echo "build/web を CENTRAL_WEB_APP_DIR に置いてください(base href: $BASE_HREF)"
