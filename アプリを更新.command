#!/bin/bash
# ------------------------------------------------------------
# RunLog を最新版にして iPhone に入れるスクリプト
# 使い方：Finder でこのファイルをダブルクリックするだけ
#   1. GitHub から最新版を取り込む
#   2. つながっている iPhone を探す
#   3. アプリを組み立てる（ビルド）
#   4. iPhone にインストールして起動する
# 7 日ごとの入れ直しにも、そのまま使えます。
# ------------------------------------------------------------
set -u
cd "$(dirname "$0")" || exit 1

BUNDLE_ID="com.assano77.runlog"
TEAM_ID="65A323HDYK"
LOG="build/last-build.log"

step() { printf "\n\033[1;33m▶ %s\033[0m\n" "$1"; }
fail() {
  printf "\n\033[1;31m✖ %s\033[0m\n\n" "$1"
  echo "この画面のスクリーンショットを Claude に送ってください。"
  echo "（詳しい記録：$(pwd)/$LOG）"
  read -r -p "Enter キーを押すと閉じます"
  exit 1
}

mkdir -p build
: > "$LOG"

# 1. 最新版を取り込む
step "1/4 GitHub から最新版を取り込んでいます…"
git fetch origin >> "$LOG" 2>&1 || fail "GitHub に接続できませんでした。インターネットにつながっているか確認してください。"
git pull --autostash --no-edit >> "$LOG" 2>&1 || { tail -n 10 "$LOG"; fail "最新版の取り込みに失敗しました。"; }
git log -1 --format="   最新の更新：%s"

# 2. iPhone を探す
step "2/4 iPhone を探しています…"
DEVICE_ID=$(xcrun devicectl list devices 2>/dev/null \
  | grep -i "iphone" \
  | grep -vi "unavailable" \
  | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}' \
  | head -n 1)
if [ -z "$DEVICE_ID" ]; then
  xcrun devicectl list devices 2>&1 | tee -a "$LOG"
  fail "iPhone が見つかりません。ケーブルでつなぐ（または同じ Wi-Fi にする）、iPhone のロックを解除する、をしてからもう一度ダブルクリックしてください。"
fi
echo "   見つかりました"

# 3. ビルド
step "3/4 アプリを組み立てています…（1〜3 分かかります）"
xcodebuild \
  -project RunLog.xcodeproj \
  -target RunLog \
  -configuration Debug \
  -sdk iphoneos \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  SYMROOT="$(pwd)/build" \
  build >> "$LOG" 2>&1 \
  || { echo ""; grep -E "error:" "$LOG" | sort -u | head -n 20; fail "組み立て（ビルド）でエラーが出ました。"; }

APP="build/Debug-iphoneos/RunLog.app"
[ -d "$APP" ] || fail "組み立てたアプリが見つかりません。"

# 4. インストール
step "4/4 iPhone にインストールしています…"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP" >> "$LOG" 2>&1 \
  || { tail -n 15 "$LOG"; fail "インストールに失敗しました。iPhone のロックを解除して、もう一度ダブルクリックしてください。"; }
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" >> "$LOG" 2>&1 || true

printf "\n\033[1;32m✔ 完了！iPhone で RunLog を確認してください\033[0m\n\n"
read -r -p "Enter キーを押すと閉じます"
