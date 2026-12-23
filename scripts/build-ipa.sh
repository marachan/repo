#!/bin/bash
# 未署名の IPA を作る。実際の署名は AltStore / Sideloadly が行う。
# 使い方: scripts/build-ipa.sh <バージョン> <ビルド番号>
set -euo pipefail
cd "$(dirname "$0")/.."

xcodebuild build -project CopipeKeyboard.xcodeproj -scheme CopipeKeyboard \
  -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build/device \
  MARKETING_VERSION="$1" CURRENT_PROJECT_VERSION="$2" CODE_SIGNING_ALLOWED=NO -quiet

rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R build/device/Build/Products/Release-iphoneos/CopipeKeyboard.app build/ipa/Payload/
app=build/ipa/Payload/CopipeKeyboard.app

# 仮署名で App Group の権限を埋め込む。これがないと AltStore が権限の存在に気づけない。
for target in "$app/PlugIns/Keyboard.appex" "$app"; do
  # 名前に英数字がないと、AltStore での登録が「invalid characters」で失敗する。
  name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$target/Info.plist")
  [[ "$name" =~ ^[A-Za-z0-9]+$ ]] || { echo "英数字ではない名前: $name"; exit 1; }
  test -f "$target/ja.lproj/InfoPlist.strings"
  codesign --force --sign - --entitlements Shared/AppGroup.entitlements --generate-entitlement-der "$target"
  codesign -d --entitlements - --xml "$target" 2>/dev/null | grep -q group.com.copipekeyboard.shared
done

(cd build/ipa && zip -qry CopipeKeyboard.ipa Payload)
ls -l build/ipa/CopipeKeyboard.ipa
