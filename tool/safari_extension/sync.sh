#!/bin/sh
# RASQ オートリダイレクトの Safari 拡張 (D-606) の中身を、rasq-browser-extension の Safari 用の書き出しから取り直す。
#   tool/safari_extension/sync.sh [rasq-browser-extension のフォルダ]   (既定 ~/dev/rasq-browser-extension)
# 書き出し(tools/build-safari.mjs)はサービスワーカーを 1 本の古典的なスクリプトにまとめる(Safari は module を受けない)。
set -eu
src="${1:-$HOME/dev/rasq-browser-extension}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
dest="$root/ios/RasqRedirect/Resources"
node "$src/tools/build-safari.mjs" "$dest"
echo "synced: $dest ($(git -C "$src" rev-parse --short HEAD 2>/dev/null || echo '?'))"
