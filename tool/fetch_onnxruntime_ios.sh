#!/usr/bin/env bash
# iOS の onnxruntime(onnxruntime-c 1.15.1)の onnxruntime.xcframework を ios/vendor/onnxruntime-c/ に置く (D-901)。
#
# なぜ: pub の onnxruntime 1.4.1 が引く onnxruntime-c / -objc 1.15.1 の取得元
# (onnxruntimepackages.z14.web.core.windows.net)が 404 になり、新しい版の取得元 download.onnxruntime.ai も
# 証明書が *.azureedge.net のもので取れない(2026-12-13 時点)。そこで Podfile はこの 2 つを
# ios/vendor/ のローカルの podspec から入れる。小さい部分(Headers・Objective-C の源)はリポジトリにあり、
# 179 MB の xcframework だけはリポジトリに入れず、このスクリプトで置く。
#
# 使い方: tool/fetch_onnxruntime_ios.sh <置き場>
#   置き場は次のどれか:
#     - onnxruntime.xcframework を含むディレクトリ(例: 前に pod install した ios/Pods/onnxruntime-c)
#     - onnxruntime.xcframework を含む .zip / .tar.gz / .tar.xz の置き場のパスか URL
#   引数を省くと $RASQ_ONNXRUNTIME_IOS_SRC を使う。
# 置いたあと、各ファイルの sha256 を ios/vendor/onnxruntime-c/onnxruntime.xcframework.sha256 と突き合わせ、
# 違えば消して失敗する(公式の 1.15.1 の pod archive から取り出した中身に固定)。
set -euo pipefail
cd "$(dirname "$0")/.."
src="${1:-${RASQ_ONNXRUNTIME_IOS_SRC:-}}"
[ -n "$src" ] || { echo "置き場(ディレクトリ・アーカイブ・URL)を渡すか RASQ_ONNXRUNTIME_IOS_SRC を設定してください" >&2; exit 2; }

dest_dir="ios/vendor/onnxruntime-c"
dest="$dest_dir/onnxruntime.xcframework"
pin="$dest_dir/onnxruntime.xcframework.sha256"

verify() {
  (cd "$dest_dir" && shasum -a 256 -c --quiet onnxruntime.xcframework.sha256) &&
    # 余計なファイルが混じっていないことも見る
    [ "$(cd "$dest_dir" && find onnxruntime.xcframework -type f | wc -l | tr -d ' ')" = "$(wc -l < "$pin" | tr -d ' ')" ]
}

if [ -d "$dest" ] && verify 2>/dev/null; then
  echo "$dest は置き済み(sha256 OK)"; exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 置き場から onnxruntime.xcframework の入ったディレクトリを $from に決める
case "$src" in
  http://*|https://*)
    archive="$tmp/archive"
    curl -L --fail --progress-bar -o "$archive" "$src"
    ;;
  *)
    if [ -d "$src" ]; then archive=""; else archive="$src"; fi
    ;;
esac
if [ -n "$archive" ]; then
  mkdir "$tmp/x"
  case "$src" in
    *.zip) ditto -x -k "$archive" "$tmp/x" ;;
    *) tar -xf "$archive" -C "$tmp/x" ;;
  esac
  from="$(dirname "$(find "$tmp/x" -type d -name onnxruntime.xcframework -prune | head -1)")"
else
  from="$src"
  [ -d "$from/onnxruntime.xcframework" ] || from="$(dirname "$src")"
fi
[ -d "$from/onnxruntime.xcframework" ] || { echo "onnxruntime.xcframework が見つかりません: $src" >&2; exit 1; }

rm -rf "$dest" "$dest.part"
# APFS なら複製(cp -c)で場所を食わない。できなければ普通に写す。
cp -R -c "$from/onnxruntime.xcframework" "$dest.part" 2>/dev/null || cp -R "$from/onnxruntime.xcframework" "$dest.part"
mv "$dest.part" "$dest"

if verify; then
  echo "$dest を置いた(sha256 OK)"
else
  echo "sha256 が $pin と合いません。消します" >&2
  rm -rf "$dest"; exit 1
fi
