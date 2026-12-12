#!/bin/sh
# Validate the exact JSON being bundled. Compile the same Swift loader used at runtime
# for the build host, including when Xcode is producing an iOS archive.
set -eu
if [ "${CONFIGURATION:-Release}" != "Release" ]; then exit 0; fi
root="${SRCROOT:-$(pwd)}"
work="${DERIVED_FILE_DIR:-$root/.build-artifacts}/edition-check"
mkdir -p "$work/modules"
sdk="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
/usr/bin/xcrun --sdk macosx swiftc -O -swift-version 5 -sdk "$sdk" \
    -module-cache-path "$work/modules" \
    "$root"/Sources/AtlasCore/*.swift "$root/Sources/AtlasCheck/main.swift" \
    -o "$work/check"
"$work/check" "$root/Content"
