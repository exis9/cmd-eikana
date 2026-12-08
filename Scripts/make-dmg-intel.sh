#!/bin/bash
# build-intel.sh が作った build/intel/⌘英かな.app から、Intel Mac 向けの配布用ディスクイメージ
# build/cmd-eikana-v<版>-x86_64.dmg を作る（create-dmg を使う。brew install create-dmg）。
#
# Developer ID の証明書が無い前提。アプリは ad hoc 署名で公証も受けていないので、受け取った人は初回に
# Gatekeeper の警告を越えて開く必要がある。その手順とライセンス全文を書いた案内（intel-dmg-readme.txt）を同梱する。
# 先に build-intel.sh を実行しておくこと。
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"

APP_NAME="⌘英かな"
ARCH="x86_64"
APP_DIR="${DIR}/build/intel/${APP_NAME}.app"
WORK="${DIR}/build/intel/dmg"
STAGING="${WORK}/staging"
BACKGROUND="${WORK}/background.png"
README_NAME="はじめにお読みください.txt"
VOLUME_NAME="${APP_NAME} (Intel)"

# ウィンドウ。アプリと Applications の並びは make-dmg.sh と同じで、その下に案内を置くぶん高さだけ広げる
WINDOW_HEIGHT=500

if [ ! -d "${APP_DIR}" ]; then
  echo "${APP_DIR} がありません。先に build-intel.sh を実行してください。" >&2
  exit 1
fi
if ! command -v create-dmg > /dev/null; then
  echo "create-dmg がありません。brew install create-dmg で入れてください。" >&2
  exit 1
fi
case " $(lipo -archs "${APP_DIR}/Contents/MacOS/${APP_NAME}") " in
  *" ${ARCH} "*) ;;
  *) echo "${APP_DIR} が ${ARCH} 向けではありません。build-intel.sh でビルドし直してください。" >&2; exit 1 ;;
esac
codesign --verify --deep --strict "${APP_DIR}"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${APP_DIR}/Contents/Info.plist")"
SPARKLE_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
  "${APP_DIR}/Contents/Frameworks/Sparkle.framework/Resources/Info.plist")"
SPARKLE_LICENSE="${DIR}/build/intel/downloads/sparkle-${SPARKLE_VERSION}/LICENSE"
if [ ! -f "${SPARKLE_LICENSE}" ]; then
  echo "${SPARKLE_LICENSE} がありません。build-intel.sh を実行すると取得されます。" >&2
  exit 1
fi
DMG="${DIR}/build/cmd-eikana-v${VERSION}-${ARCH}.dmg"

echo "==> background"
mkdir -p "${WORK}"
swift "${DIR}/Scripts/make-dmg-background.swift" "${BACKGROUND}" "${WINDOW_HEIGHT}"

# create-dmg は元フォルダの中身をすべて入れるので、staging にはアプリと案内だけを置く。
# Applications フォルダは --app-drop-link で入る。
echo "==> staging"
rm -rf "${STAGING}"
mkdir -p "${STAGING}"
ditto "${APP_DIR}" "${STAGING}/${APP_NAME}.app"
README="${STAGING}/${README_NAME}"
{
  sed "s/{{VERSION}}/${VERSION}/g" "${DIR}/Scripts/intel-dmg-readme.txt"
  printf '\n\n---------- ⌘英かな (MIT License) ----------\n\n'
  cat "${DIR}/LICENSE"
  printf '\n\n---------- Sparkle %s ----------\n\n' "${SPARKLE_VERSION}"
  cat "${SPARKLE_LICENSE}"
} > "${README}"
# テキストエディットやクイックルックが文字コードを取り違えないよう、UTF-8 であることを属性で示す
xattr -w com.apple.TextEncoding "UTF-8;134217984" "${README}"

echo "==> create-dmg"
rm -f "${DMG}"
CREATE_DMG_ARGS=(
  --volname "${VOLUME_NAME}"
  --volicon "${APP_DIR}/Contents/Resources/AppIcon.icns"
  --background "${BACKGROUND}"
  --window-pos 200 120
  --window-size 660 "${WINDOW_HEIGHT}"
  --icon-size 128
  --icon "${APP_NAME}.app" 165 190
  --hide-extension "${APP_NAME}.app"
  --app-drop-link 495 190
  --icon "${README_NAME}" 330 370
)
create-dmg "${CREATE_DMG_ARGS[@]}" "${DMG}" "${STAGING}"

# 出来上がったイメージを読み取り専用でマウントし、中のアプリがそのまま使えることを確かめる
echo "==> verify"
hdiutil verify -quiet "${DMG}"
MOUNT="$(mktemp -d "${WORK}/mount.XXXXXX")"
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "${MOUNT}" -quiet "${DMG}"
trap 'hdiutil detach -quiet "${MOUNT}" 2>/dev/null || true; rmdir "${MOUNT}" 2>/dev/null || true' EXIT
codesign --verify --deep --strict "${MOUNT}/${APP_NAME}.app"
echo "    $(lipo -archs "${MOUNT}/${APP_NAME}.app/Contents/MacOS/${APP_NAME}"): ${APP_NAME}.app"
test -f "${MOUNT}/${README_NAME}"
test -L "${MOUNT}/Applications"

echo "==> done: ${DMG}"
