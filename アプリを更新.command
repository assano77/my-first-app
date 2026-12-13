#!/bin/bash
# ------------------------------------------------------------
# Paceprint を最新版にして iPhone に入れるスクリプト
# 使い方：GitHub Desktop で Pull origin → このファイルをダブルクリック
#   1. GitHub から最新版を取り込む（できない場合は GitHub Desktop で取り込んだ版を使う）
#   2. つながっている iPhone を探す
#   3. アプリを組み立てる（ビルド）
#   4. iPhone にインストールして起動する
# 7 日ごとの入れ直しにも、そのまま使えます。
# ------------------------------------------------------------
set -u
cd "$(dirname "$0")" || exit 1
SCRIPT_NAME="$(basename "$0")"

BUNDLE_ID="com.assano77.runlog"
TEAM_ID="65A323HDYK"
# 組み立て用のファイルは iCloud と同期されない場所に置く（「書類」が iCloud 同期だとロックされるため）
WORK_DIR="$HOME/Library/Caches/RunLog-build"
LOG="${WORK_DIR}/last-build.log"
DEVICES_JSON="${WORK_DIR}/devices.json"

# Xcode 本体のツールを使う（コマンドラインツールだけの設定になっていても動くように）
find_xcode() {
  for app in /Applications/Xcode.app /Applications/Xcode*.app "$HOME/Applications/Xcode.app" "$HOME/Applications"/Xcode*.app; do
    if [ -x "$app/Contents/Developer/usr/bin/xcodebuild" ]; then echo "$app"; return; fi
  done
  # 別の場所・別の名前で入っている場合は Spotlight で探す
  mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" 2>/dev/null | head -n 1
}
XCODE_APP="$(find_xcode)"
if [ -n "$XCODE_APP" ] && [ -d "$XCODE_APP/Contents/Developer" ]; then
  export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"
fi

step() { printf "\n\033[1;33m▶ %s\033[0m\n" "$1"; }
note() { printf "   \033[0;36m%s\033[0m\n" "$1"; }
export GIT_TERMINAL_PROMPT=0   # パスワードを聞かれて止まらないように
fail() {
  printf "\n\033[1;31m✖ %s\033[0m\n\n" "$1"
  echo "この画面のスクリーンショットを Claude に送ってください。"
  echo "（詳しい記録：${LOG}）"
  read -r -p "Enter キーを押すと閉じます"
  exit 1
}

mkdir -p "$WORK_DIR"
: > "$LOG"

# ------------------------------------------------------------
# 1. 最新版を取り込む
# ------------------------------------------------------------
step "1/4 最新版を確認しています…"
BEFORE=$(git rev-parse HEAD 2>/dev/null)
if git fetch origin >> "$LOG" 2>&1 && git pull --autostash --no-edit >> "$LOG" 2>&1; then
  AFTER=$(git rev-parse HEAD 2>/dev/null)
  # このスクリプト自体が新しくなっていたら、新しい方でやり直す
  if [ "$BEFORE" != "$AFTER" ] && [ -z "${RUNLOG_RESTARTED:-}" ] \
     && ! git diff --quiet "$BEFORE" "$AFTER" -- "$SCRIPT_NAME"; then
    note "（更新用のファイル自体が新しくなったので、新しい方でやり直します）"
    RUNLOG_RESTARTED=1 exec bash "./$SCRIPT_NAME"
  fi
else
  note "GitHub Desktop で取り込んだ版を使います（Pull origin を先に押しておいてください）"
fi
git log -1 --format="   今の版：%s"

# ------------------------------------------------------------
# 2. iPhone を探す
# ------------------------------------------------------------
step "2/4 iPhone を探しています…"
echo "   使う Xcode：${XCODE_APP:-（見つかりません）}"
xcrun --find devicectl >/dev/null 2>&1 \
  || fail "Xcode のツールが見つかりません。Xcode を一度開いて、追加のインストールが出たら完了させてください。Xcode を「アプリケーション」フォルダ以外に置いている場合は、そのことを Claude に伝えてください。"

rm -f "$DEVICES_JSON"
xcrun devicectl list devices --json-output "$DEVICES_JSON" >> "$LOG" 2>&1

# JSON の中身を 1 台ずつ調べる（iPhone で、ペアリング済みのものを選ぶ）
value() { plutil -extract "result.devices.$1.$2" raw -o - "$DEVICES_JSON" 2>/dev/null; }
DEVICE_ID=""
DEVICE_NAME=""
FALLBACK_ID=""
FALLBACK_NAME=""
if [ -f "$DEVICES_JSON" ]; then
  i=0
  while id=$(value "$i" "identifier"); do
    type=$(value "$i" "hardwareProperties.deviceType")
    platform=$(value "$i" "hardwareProperties.platform")
    pairing=$(value "$i" "connectionProperties.pairingState")
    tunnel=$(value "$i" "connectionProperties.tunnelState")
    name=$(value "$i" "deviceProperties.name")
    if [ "$type" = "iPhone" ] || [ "$platform" = "iOS" ]; then
      if [ "$pairing" = "paired" ] && [ "$tunnel" != "unavailable" ] && [ -z "$DEVICE_ID" ]; then
        DEVICE_ID="$id"; DEVICE_NAME="$name"
      elif [ -z "$FALLBACK_ID" ]; then
        FALLBACK_ID="$id"; FALLBACK_NAME="$name"
      fi
    fi
    i=$((i + 1))
  done
fi

# 見つからなければ、ペアリング状態がわからない iPhone でも試す
if [ -z "$DEVICE_ID" ] && [ -n "$FALLBACK_ID" ]; then
  DEVICE_ID="$FALLBACK_ID"; DEVICE_NAME="$FALLBACK_NAME"
fi

# それでもだめなら、文字の一覧から探す
if [ -z "$DEVICE_ID" ]; then
  DEVICE_ID=$(xcrun devicectl list devices 2>/dev/null \
    | grep -v -i "unavailable" \
    | grep -i -E "iphone" \
    | grep -o -i -E '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}' \
    | head -n 1)
fi

if [ -z "$DEVICE_ID" ]; then
  echo ""
  echo "---- Mac から見えている機器の一覧 ----"
  xcrun devicectl list devices 2>&1 | tee -a "$LOG"
  echo "--------------------------------------"
  fail "iPhone が見つかりません。iPhone のロックを解除し、「このコンピュータを信頼」が出ていたら「信頼」を押してから、もう一度ダブルクリックしてください。"
fi
echo "   見つかりました：${DEVICE_NAME:-iPhone}"

# ------------------------------------------------------------
# 3. ビルド
# ------------------------------------------------------------
step "3/4 アプリを組み立てています…（1〜3 分かかります）"
build_app() {
  xcodebuild \
    -project RunLog.xcodeproj \
    -target RunLog \
    -configuration Debug \
    -sdk iphoneos \
    -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    SYMROOT="${WORK_DIR}/products" \
    OBJROOT="${WORK_DIR}/intermediates" \
    build >> "$LOG" 2>&1
}
BUILD_OK=""
for attempt in 1 2 3; do
  if build_app; then BUILD_OK=1; break; fi
  # 「database is locked」は少し待つと直ることが多いので、やり直す
  if grep -q "database is locked" "$LOG" && [ "$attempt" -lt 3 ]; then
    note "少し待ってからやり直します…（${attempt} 回目）"
    sleep 5
    continue
  fi
  break
done
if [ -z "$BUILD_OK" ]; then
  echo ""
  grep -E "error:" "$LOG" | sort -u | head -n 20
  fail "組み立て（ビルド）でエラーが出ました。"
fi

APP="${WORK_DIR}/products/Debug-iphoneos/RunLog.app"
[ -d "$APP" ] || fail "組み立てたアプリが見つかりません。"

# ------------------------------------------------------------
# 4. インストール
# ------------------------------------------------------------
step "4/4 iPhone にインストールしています…"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP" >> "$LOG" 2>&1 \
  || { tail -n 15 "$LOG"; fail "インストールに失敗しました。iPhone のロックを解除して、もう一度ダブルクリックしてください。"; }
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" >> "$LOG" 2>&1 || true

printf "\n\033[1;32m✔ 完了！iPhone で Paceprint を確認してください\033[0m\n\n"
read -r -p "Enter キーを押すと閉じます"
