#!/usr/bin/env bash
# プレビュー録画用: テスト用の接続先(ダミーの SNS + デモの Central、D-359 / D-360)を焼き込んで起動する。
#
#   tool/run_preview.sh [-d <device>] [--address <ダミー環境のアドレス>] [flutter run のほかの引数…]
#
# ダミー環境は rasq-preview-assets の `dummy/run_all.sh`(録画開始の予約は `--start-at 19:00`)。
# ローカルデータで録画: tool/run_preview.sh --offline --autoplay -d <device>
# --offline だけなら手動操作。--autoplay はページを巡り、コンポーザー・共有・ASTell・予定・設定の FOW を操作する。
# --assets <rasq-preview-assets のローカルチェックアウト> で公開台本の投稿を使用。
# 写真・アバターも出す場合は --asset-base http://<ダミー環境>:9101/files/ を付ける。
# 自動巡回は Esc または別画面への手動移動で止める。各場面の滞在秒数と操作時刻は tool/web/demo_script.dart で調整できる。
# アプリの設定 → RASQ サーバー →「テスト用の接続先」でも同じことができる(ビルドし直さずに切り替えたいとき)。
set -euo pipefail
ADDR="127.0.0.1"
ARGS=()
OFFLINE=0
AUTOPLAY=false
ASSET_ROOT=""
ASSET_BASE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --offline) OFFLINE=1 ;;
    --autoplay) OFFLINE=1; AUTOPLAY=true ;;
    --address) ADDR="$2"; shift ;;
    --assets) ASSET_ROOT="$2"; OFFLINE=1; shift ;;
    --asset-base) ASSET_BASE="$2"; shift ;;
    *) ARGS+=("$1") ;;
  esac
  shift
done
if [ -n "$ASSET_ROOT" ]; then
  ASSET_ROOT="$(cd -- "$ASSET_ROOT" && pwd)"
fi
cd "$(dirname "$0")/.."
if [ "$OFFLINE" -eq 1 ]; then
  if [ -n "$ASSET_ROOT" ]; then
    DEMO_DIR="$(mktemp -d)"
    DEMO_FIXTURE="$DEMO_DIR/fixture.json"
    trap 'rm -f -- "$DEMO_FIXTURE"; rmdir -- "$DEMO_DIR"' EXIT
    ASSET_ARGS=()
    if [ -n "$ASSET_BASE" ]; then
      ASSET_ARGS=(--asset-base "$ASSET_BASE")
    fi
    python3 tool/web/demo_assets.py "$ASSET_ROOT" "$DEMO_FIXTURE" ${ASSET_ARGS[@]+"${ASSET_ARGS[@]}"}
    flutter run ${ARGS[@]+"${ARGS[@]}"} -t tool/web/demo_main.dart \
      --dart-define=RASQ_DEMO_AUTOPLAY="$AUTOPLAY" --dart-define-from-file="$DEMO_FIXTURE"
    exit
  fi
  exec flutter run ${ARGS[@]+"${ARGS[@]}"} -t tool/web/demo_main.dart \
    --dart-define=RASQ_DEMO_AUTOPLAY="$AUTOPLAY"
fi
exec flutter run ${ARGS[@]+"${ARGS[@]}"} \
  --dart-define=RASQ_DEV_SNS_BASE="misskey.rasq.test=http://$ADDR:9101,mstdn.rasq.test=http://$ADDR:9102,bsky.rasq.test=http://$ADDR:9103" \
  --dart-define=RASQ_CENTRAL_URL="http://$ADDR:8080"
