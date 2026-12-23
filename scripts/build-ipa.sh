#!/bin/bash
# 未署名の IPA を build/dist に作る。実際の署名は AltStore / Sideloadly が行う。
# 使い方: scripts/build-ipa.sh <フォルダ> <スキーム> <entitlements、なければ空文字> <バージョン> <ビルド番号>
set -euo pipefail
cd "$(dirname "$0")/../$1"
scheme=$2 entitlements=$3

xcodebuild build -project "$scheme.xcodeproj" -scheme "$scheme" \
  -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build/device \
  MARKETING_VERSION="$4" CURRENT_PROJECT_VERSION="$5" CODE_SIGNING_ALLOWED=NO -quiet

rm -rf build/ipa
mkdir -p build/ipa/Payload build/dist
app="build/ipa/Payload/$scheme.app"
cp -R "build/device/Build/Products/Release-iphoneos/$scheme.app" "$app"

shopt -s nullglob
for target in "$app"/PlugIns/*.appex "$app"; do
  # 名前に英数字がないと、AltStore での登録が「invalid characters」で失敗する。
  name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$target/Info.plist")
  [[ "$name" =~ ^[A-Za-z0-9]+$ ]] || { echo "英数字ではない名前: $name"; exit 1; }
  test -f "$target/ja.lproj/InfoPlist.strings"
  if [ -n "$entitlements" ]; then
    # 仮署名で権限を埋め込む。これがないと AltStore が権限の存在に気づけない。
    codesign --force --sign - --entitlements "$entitlements" --generate-entitlement-der "$target"
    codesign -d --entitlements - --xml "$target" 2>/dev/null | grep -q application-groups
  else
    codesign --force --sign - "$target"
  fi
done

(cd build/ipa && zip -qry "../dist/$scheme.ipa" Payload)
ls -l build/dist
