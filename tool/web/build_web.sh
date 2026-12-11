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
# - RASQ_WEB_TINY=1 で、通常版に極低リソース版(RASQ_ULTRA_LOW_RESOURCE、iPad / スマートフォン向け)を `tiny/` として同梱する
#   (D-875)。どちらを読むかは flutter_bootstrap.js(web/ の雛形)が開いた端末で決める(`?build=tiny|full|auto` で選べる)。
#   ビルドは 2 回になる。RASQ_ULTRA_LOW_RESOURCE=true だけなら、極低リソース版だけを作る(比べる用)。
# - 開発用の http の Central を指すときは、ブラウザの安全なコンテキストの制限(localStorage へ逃がす保存、D-295)に注意。
set -euo pipefail

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
BASE_HREF="${BASE_HREF:-/app/}"
case "$BASE_HREF" in
  /*/ | /) ;;
  *) echo "BASE_HREF は / で始まり / で終わる形に(今: $BASE_HREF)" >&2; exit 1 ;;
esac

ultra_low_resource="${RASQ_ULTRA_LOW_RESOURCE:-false}"
case "$ultra_low_resource" in
  true | false) ;;
  *) echo "RASQ_ULTRA_LOW_RESOURCE は true または false を指定してください" >&2; exit 1 ;;
esac
with_tiny="${RASQ_WEB_TINY:-0}"
case "$with_tiny" in
  0 | 1) ;;
  *) echo "RASQ_WEB_TINY は 0 または 1 を指定してください" >&2; exit 1 ;;
esac
if [ "$with_tiny" = 1 ] && [ "$ultra_low_resource" = true ]; then
  echo "RASQ_WEB_TINY=1 は通常版に同梱するときに使います(RASQ_ULTRA_LOW_RESOURCE=true と一緒には使えません)" >&2
  exit 1
fi
tiny_wasm="${RASQ_WEB_TINY_WASM:-0}"
case "$tiny_wasm" in
  0 | 1) ;;
  *) echo "RASQ_WEB_TINY_WASM は 0 または 1 を指定してください" >&2; exit 1 ;;
esac
if [ "$tiny_wasm" = 1 ] && [ "$with_tiny" = 0 ] && [ "$ultra_low_resource" = false ]; then
  echo "RASQ_WEB_TINY_WASM=1 には RASQ_WEB_TINY=1 または RASQ_ULTRA_LOW_RESOURCE=true が必要です" >&2
  exit 1
fi
defines=()
for k in RASQ_CENTRAL_URL ORGATE_BASE_URL RASQ_WEB_APP_URL RASQ_ML_BASE_URL RASQ_ADSENSE_CLIENT RASQ_ADSENSE_SLOT; do
  v="${!k:-}"
  if [ -n "$v" ]; then defines+=("--dart-define=$k=$v"); fi
done

cd "$HERE"
build() { # $1 = true / false(極低リソース版か)、残りは flutter build web へ
  local ultra="$1"
  shift
  # wasm で組まないときは、dart2js と並んで走る wasm の試しコンパイル(dry run)を止める。CI で dart2js と合わせて
  # メモリを使い切り、OOM で殺されていた(exit -9、パイプライン #2035、D-894)。
  if [ "$ultra" = true ] && [ "$tiny_wasm" = 1 ]; then set -- "$@" --wasm; else set -- "$@" --no-wasm-dry-run; fi
  flutter build web --release --base-href "$BASE_HREF" ${defines[@]+"${defines[@]}"} "--dart-define=RASQ_ULTRA_LOW_RESOURCE=$ultra" "$@"
}

# flutter_bootstrap.js の印(web/flutter_bootstrap.js の rasqBuild / rasqHasTiny)を書き換える。
mark() { # $1 = ファイル、$2 = "full" / "tiny"、$3 = true / false
  sed -e "s/^var rasqBuild = \"full\";/var rasqBuild = \"$2\";/" -e "s/^var rasqHasTiny = false;/var rasqHasTiny = $3;/" "$1" > "$1.tmp"
  mv "$1.tmp" "$1"
  grep -q "^var rasqBuild = \"$2\";" "$1" && grep -q "^var rasqHasTiny = $3;" "$1" || { echo "$1 の印を書き換えられませんでした" >&2; exit 1; }
}

# 通常版と極低リソース版は別々のビルド構成を使う。Flutter が生成した tiny の構成に
# Wasm の入口と JS フォールバックが含まれるとき、ローダーがブラウザに合う方を選ぶ。
embed_tiny_config() {
  local tiny_config
  tiny_config="$(sed -n 's/^_flutter\.buildConfig = /var rasqTinyConfig = /p' "$1")"
  [ -n "$tiny_config" ] || { echo "極低リソース版の Flutter ビルド構成が見つかりません" >&2; exit 1; }
  awk '
    FNR == NR { config = $0; next }
    /^var rasqTinyConfig = null;/ { print config; embedded = 1; next }
    { print }
    END { if (!embedded) exit 1 }
  ' <(printf '%s\n' "$tiny_config") "$2" > "$2.tmp"
  mv "$2.tmp" "$2"
}

if [ "$with_tiny" = 1 ]; then
  # 先に極低リソース版を別の置き場へ(通常版のビルドは build/web を作り直すので)。
  rm -rf build/web-tiny
  build true --output "$HERE/build/web-tiny" "$@"
  build false "$@"
  embed_tiny_config build/web-tiny/flutter_bootstrap.js build/web/flutter_bootstrap.js
  # 読み込みは通常版の index.html / flutter_bootstrap.js から(極低リソース版の入口は要らない)。
  rm -f build/web-tiny/index.html build/web-tiny/flutter_bootstrap.js
  rm -rf build/web/tiny
  mv build/web-tiny build/web/tiny
  mark build/web/flutter_bootstrap.js full true
elif [ "$ultra_low_resource" = true ]; then
  build true "$@"
  mark build/web/flutter_bootstrap.js tiny false
else
  build false "$@"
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
