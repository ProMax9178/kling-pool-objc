#!/usr/bin/env bash
# 在 Linux 上交叉编译 KlingPool，产出未签名 IPA
set -euo pipefail

SDK_PATH="${SDK_PATH:?需要设置 SDK_PATH 指向 iPhoneOS*.sdk}"
CC="${CC:-clang}"
MIN_IOS="${MIN_IOS:-15.0}"
NAME="KlingPool"
TARGET="arm64-apple-ios${MIN_IOS}"

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

echo "== 环境 =="
"$CC" --version | head -2
echo "SDK: $SDK_PATH"
ls "$SDK_PATH/System/Library/Frameworks/UIKit.framework/UIKit.tbd" >/dev/null \
  && echo "UIKit.tbd OK"

FLAGS=(-target "$TARGET" -isysroot "$SDK_PATH" -fobjc-arc -O2
       -Wno-deprecated-declarations -Wno-unused-parameter -I Sources)

echo "== 生成图标 =="
mkdir -p build/icons
for sz in 120 180 1024; do
  ICON_SIZE=$sz node tools/mkicons.mjs "build/icons/AppIcon${sz}.png" >/dev/null
done
ls -l build/icons

echo "== 编译 =="
rm -rf build/obj
mkdir -p build/obj
OBJS=()
for f in Sources/*.m; do
  base="$(basename "$f" .m)"
  echo "  CC $base"
  "$CC" "${FLAGS[@]}" -c "$f" -o "build/obj/$base.o"
  OBJS+=("build/obj/$base.o")
done

echo "== 链接 =="
"$CC" "${FLAGS[@]}" "${OBJS[@]}" -o "build/$NAME" \
  -fuse-ld=lld \
  -framework UIKit -framework Foundation -framework Security \
  -framework CoreGraphics -framework QuartzCore -framework WebKit
file "build/$NAME"
llvm-objdump --macho --dylibs-used "build/$NAME" || true

echo "== 组装 .app =="
APP="build/Payload/$NAME.app"
rm -rf build/Payload
mkdir -p "$APP"
cp "build/$NAME" "$APP/"
cp Info.plist "$APP/"
printf 'APPL????' > "$APP/PkgInfo"
cp build/icons/AppIcon120.png "$APP/AppIcon60x60@2x.png"
cp build/icons/AppIcon180.png "$APP/AppIcon60x60@3x.png"
cp build/icons/AppIcon1024.png "$APP/AppIcon1024.png"
chmod +x "$APP/$NAME"
ls -lh "$APP"

echo "== 打包 IPA =="
rm -f "build/${NAME}-unsigned.ipa"
( cd build && zip -qry "${NAME}-unsigned.ipa" Payload )
ls -lh "build/${NAME}-unsigned.ipa"
unzip -l "build/${NAME}-unsigned.ipa"
echo "DONE"
