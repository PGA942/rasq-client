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
# 実際のSNSプラグインで録画: --autoplay --dummy-api --address <ダミー環境>
# 同じ機械でダミーSNSを一緒に起動: --autoplay --start-dummy <rasq-preview-assetsのチェックアウト>
# 自動巡回は Esc または別画面への手動移動で止める。各場面の滞在秒数と操作時刻は lib/features/demo/demo_script.dart で調整できる。
# アプリの設定 → RASQ サーバー →「テスト用の接続先」でも同じことができる(ビルドし直さずに切り替えたいとき)。
set -euo pipefail
ADDR="127.0.0.1"
ARGS=()
OFFLINE=0
AUTOPLAY=false
ASSET_ROOT=""
ASSET_BASE=""
DUMMY_API=false
DUMMY_ROOT=""
DUMMY_PID=""
DEMO_DIR=""
DEMO_FIXTURE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --offline) OFFLINE=1 ;;
    --autoplay) OFFLINE=1; AUTOPLAY=true ;;
    --address) ADDR="$2"; shift ;;
    --assets) ASSET_ROOT="$2"; OFFLINE=1; shift ;;
    --asset-base) ASSET_BASE="$2"; shift ;;
    --dummy-api) DUMMY_API=true; OFFLINE=1 ;;
    --start-dummy) DUMMY_ROOT="$2"; DUMMY_API=true; OFFLINE=1; shift ;;
    *) ARGS+=("$1") ;;
  esac
  shift
done
if [ -n "$ASSET_ROOT" ]; then
  ASSET_ROOT="$(cd -- "$ASSET_ROOT" && pwd)"
fi
if [ -n "$DUMMY_ROOT" ]; then
  DUMMY_ROOT="$(cd -- "$DUMMY_ROOT" && pwd)"
fi
cd "$(dirname "$0")/.."
if [ "$OFFLINE" -eq 1 ]; then
  cleanup() {
    if [ -n "$DUMMY_PID" ]; then
      kill "$DUMMY_PID" 2>/dev/null || true
      wait "$DUMMY_PID" 2>/dev/null || true
    fi
    if [ -n "$DEMO_DIR" ]; then
      rm -f -- "$DEMO_FIXTURE"
      rmdir -- "$DEMO_DIR"
    fi
  }
  trap cleanup EXIT
  DEMO_ARGS=(--dart-define="RASQ_DEMO_AUTOPLAY=$AUTOPLAY")
  if [ -n "$DUMMY_ROOT" ]; then
    if [ "$ADDR" != "127.0.0.1" ]; then
      echo '--start-dummy uses loopback. For a device, start the server separately and use --dummy-api --address.' >&2
      exit 2
    fi
    DUMMY_STATUS="http://127.0.0.1:9101/_control/status"
    if curl -fsS --max-time 1 "$DUMMY_STATUS" >/dev/null 2>&1; then
      echo 'A dummy server is already running. Use --dummy-api to connect to it.' >&2
      exit 2
    fi
    DUMMY_PYTHON=python3
    if [ -x "$DUMMY_ROOT/.venv/bin/python" ]; then DUMMY_PYTHON="$DUMMY_ROOT/.venv/bin/python"; fi
    "$DUMMY_PYTHON" "$DUMMY_ROOT/dummy/server.py" --services misskey --start-in 0 &
    DUMMY_PID=$!
    for attempt in {1..12}; do
      if curl -fsS --max-time 1 "$DUMMY_STATUS" >/dev/null 2>&1; then break; fi
      if ! kill -0 "$DUMMY_PID" 2>/dev/null || [ "$attempt" -eq 12 ]; then
        echo 'The dummy Misskey server did not start.' >&2
        exit 1
      fi
      sleep 1
    done
  fi
  if [ "$DUMMY_API" = true ]; then
    DEMO_ARGS+=(--dart-define=RASQ_DEMO_DUMMY_API=true --dart-define="RASQ_DEV_SNS_BASE=misskey.rasq.test=http://$ADDR:9101")
  fi
  if [ -n "$ASSET_ROOT" ]; then
    DEMO_DIR="$(mktemp -d)"
    DEMO_FIXTURE="$DEMO_DIR/fixture.json"
    ASSET_ARGS=()
    if [ -n "$ASSET_BASE" ]; then
      ASSET_ARGS=(--asset-base "$ASSET_BASE")
    fi
    python3 tool/web/demo_assets.py "$ASSET_ROOT" "$DEMO_FIXTURE" ${ASSET_ARGS[@]+"${ASSET_ARGS[@]}"}
    DEMO_ARGS+=(--dart-define-from-file="$DEMO_FIXTURE")
  fi
  flutter run ${ARGS[@]+"${ARGS[@]}"} -t tool/web/demo_main.dart "${DEMO_ARGS[@]}"
  exit
fi
exec flutter run ${ARGS[@]+"${ARGS[@]}"} \
  --dart-define=RASQ_DEV_SNS_BASE="misskey.rasq.test=http://$ADDR:9101,mstdn.rasq.test=http://$ADDR:9102,bsky.rasq.test=http://$ADDR:9103" \
  --dart-define=RASQ_CENTRAL_URL="http://$ADDR:8080"
