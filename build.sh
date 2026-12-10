#!/bin/bash
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
output_dir="$source_dir/dist"
app_name='PowerA Utilities.app'

mkdir -p "$output_dir"
build_dir="$(mktemp -d "$output_dir/.powera-build.XXXXXX")"
trap 'rm -r "$build_dir"' EXIT
app="$build_dir/$app_name"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"

plutil -lint "$source_dir/Info.plist"
cp "$source_dir/Info.plist" "$app/Contents/Info.plist"
xcrun --sdk macosx swiftc -parse-as-library -warnings-as-errors -module-cache-path "$build_dir/module-cache" \
    "$source_dir/GenerateIcons.swift" -o "$build_dir/generate-icons"
"$build_dir/generate-icons" "$build_dir/PowerA.iconset" "$resources"
iconutil --convert icns "$build_dir/PowerA.iconset" --output "$resources/PowerA.icns"
xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macosx13.0" \
    -O -parse-as-library -warnings-as-errors -module-cache-path "$build_dir/module-cache" \
    "$source_dir/PowerAController.swift" "$source_dir/PowerAPanel.swift" "$source_dir/PowerAUtilities.swift" \
    -o "$app/Contents/MacOS/PowerAUtilities"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto "$app" "$output_dir/$app_name"
echo "$output_dir/$app_name"
