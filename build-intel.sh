#!/bin/bash
# Intel (x86_64) Mac 向けの ⌘英かな.app を組み立てる。Xcode は不要で、Command Line Tools だけで動く。
#
# Main.storyboard・MainMenu.xib・アイコンのコンパイルには Xcode (ibtool / actool) が要る。
# そこで同じ版の公式リリース（arm64）からコンパイル済みのリソースと Sparkle.framework（もともと Universal）を流用し、
# 本体とヘルパーの実行ファイルだけを x86_64 でビルドして差し替える。
# ソースの版（cmd-eikana/Info.plist）と同じ版のリリースを使うので、ソースを更新したらそのまま再実行すればよい。
#
# 出力: build/intel/⌘英かな.app（ad hoc 署名）
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"

APP_NAME="⌘英かな"
# Xcode が PRODUCT_NAME「⌘英かな」から作るモジュール名。storyboard のクラス参照（_TtC10_英かな…）がこれを前提にしている
MODULE_NAME="_英かな"
ARCH="x86_64"
MIN_MACOS="13.0"

VERSION="$(plutil -extract CFBundleShortVersionString raw "${DIR}/cmd-eikana/Info.plist")"
SPARKLE_VERSION="$(plutil -extract pins.0.state.version raw \
  "${DIR}/${APP_NAME}.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved")"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

WORK="${DIR}/build/intel"
DOWNLOADS="${WORK}/downloads"
RELEASE_ZIP="${DOWNLOADS}/cmd-eikana-v${VERSION}-arm64.zip"
RELEASE_DIR="${DOWNLOADS}/release-v${VERSION}"
SPARKLE_TAR="${DOWNLOADS}/Sparkle-${SPARKLE_VERSION}.tar.xz"
SPARKLE_DIR="${DOWNLOADS}/sparkle-${SPARKLE_VERSION}"
APP_DIR="${WORK}/${APP_NAME}.app"
CONTENTS="${APP_DIR}/Contents"

echo "==> ${APP_NAME} v${VERSION} を ${ARCH} 向けに組み立てる（Sparkle ${SPARKLE_VERSION}, SDK $(xcrun --sdk macosx --show-sdk-version)）"
mkdir -p "${DOWNLOADS}"

# 公式リリース（コンパイル済みリソースと Sparkle.framework の取り出し元）
if [ ! -d "${RELEASE_DIR}/${APP_NAME}.app" ]; then
  echo "==> download release v${VERSION}"
  curl -fL --retry 3 -o "${RELEASE_ZIP}" \
    "https://github.com/dominion525/cmd-eikana/releases/download/v${VERSION}/cmd-eikana-v${VERSION}-arm64.zip"
  rm -rf "${RELEASE_DIR}"
  ditto -x -k "${RELEASE_ZIP}" "${RELEASE_DIR}"
fi
RELEASE_APP="${RELEASE_DIR}/${APP_NAME}.app"
RELEASE_VERSION="$(plutil -extract CFBundleShortVersionString raw "${RELEASE_APP}/Contents/Info.plist")"
if [ "${RELEASE_VERSION}" != "${VERSION}" ]; then
  echo "リリースの版 (${RELEASE_VERSION}) がソースの版 (${VERSION}) と一致しません" >&2
  exit 1
fi

# Sparkle の配布物（コンパイルに使うヘッダーと module map。リリースのアプリには入っていない）
if [ ! -d "${SPARKLE_DIR}/Sparkle.framework/Modules" ]; then
  echo "==> download Sparkle ${SPARKLE_VERSION}"
  curl -fL --retry 3 -o "${SPARKLE_TAR}" \
    "https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-${SPARKLE_VERSION}.tar.xz"
  rm -rf "${SPARKLE_DIR}"
  mkdir -p "${SPARKLE_DIR}"
  tar -xJf "${SPARKLE_TAR}" -C "${SPARKLE_DIR}"
fi

echo "==> bundle（公式リリースを複製）"
rm -rf "${APP_DIR}"
ditto "${RELEASE_APP}" "${APP_DIR}"
# 公式版の署名は差し替えた実行ファイルと合わなくなるので外しておく（下で署名し直す）
rm -rf "${CONTENTS}/_CodeSignature" "${CONTENTS}/CodeResources"

echo "==> swiftc (${ARCH})"
xcrun swiftc \
  -target "${ARCH}-apple-macos${MIN_MACOS}" -sdk "${SDK}" \
  -swift-version 5 -O -whole-module-optimization -parse-as-library \
  -module-name "${MODULE_NAME}" \
  -F "${SPARKLE_DIR}" -framework Sparkle \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  -o "${CONTENTS}/MacOS/${APP_NAME}" \
  "${DIR}"/cmd-eikana/*.swift

echo "==> clang (${ARCH}) cmd-eikana-helper"
HELPER="${CONTENTS}/Library/LoginItems/cmd-eikana-helper.app"
rm -rf "${HELPER}/Contents/_CodeSignature"
xcrun clang \
  -target "${ARCH}-apple-macos${MIN_MACOS}" -isysroot "${SDK}" \
  -fobjc-arc -fmodules -O3 \
  -framework Cocoa \
  -o "${HELPER}/Contents/MacOS/cmd-eikana-helper" \
  "${DIR}"/cmd-eikana-helper/main.m "${DIR}"/cmd-eikana-helper/AppDelegate.m

# ad hoc 署名。順序と方法は build.sh と同じ（Sparkle が文書化している順で内側から、--deep は使わない）。
# ad hoc 署名はビルドのたびに変わるので、ビルドし直したらアクセシビリティ等の許可を付け直す必要がある。
echo "==> codesign (ad-hoc)"
SIGN=(--force --sign -)
SPARKLE="${CONTENTS}/Frameworks/Sparkle.framework"
SPARKLE_B="${SPARKLE}/Versions/B"
codesign "${SIGN[@]}" "${SPARKLE_B}/XPCServices/Installer.xpc"
codesign "${SIGN[@]}" --preserve-metadata=entitlements "${SPARKLE_B}/XPCServices/Downloader.xpc"
codesign "${SIGN[@]}" "${SPARKLE_B}/Autoupdate"
codesign "${SIGN[@]}" "${SPARKLE_B}/Updater.app"
codesign "${SIGN[@]}" "${SPARKLE}"
codesign "${SIGN[@]}" "${HELPER}"
codesign "${SIGN[@]}" "${APP_DIR}"

echo "==> verify"
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"
for bin in "${CONTENTS}/MacOS/${APP_NAME}" "${HELPER}/Contents/MacOS/cmd-eikana-helper" "${SPARKLE_B}/Sparkle"; do
  archs="$(lipo -archs "${bin}")"
  echo "    $(basename "${bin}"): ${archs}"
  case " ${archs} " in
    *" ${ARCH} "*) ;;
    *) echo "${bin} に ${ARCH} が含まれていません" >&2; exit 1 ;;
  esac
done

echo "==> done: ${APP_DIR}"
