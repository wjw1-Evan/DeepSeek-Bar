#!/bin/bash
# Regenerate AppIcon-1024.png and AppIcon.icns from AppIcon.svg.
set -euo pipefail
cd "$(dirname "$0")"

rm -rf AppIcon.iconset
qlmanage -t -s 1024 -o . AppIcon.svg >/dev/null 2>&1
mv AppIcon.svg.png AppIcon-1024.png

mkdir AppIcon.iconset
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" AppIcon-1024.png --out "AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" AppIcon-1024.png --out "AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns AppIcon.iconset -o AppIcon.icns
rm -rf AppIcon.iconset

echo "Regenerated AppIcon-1024.png and AppIcon.icns from AppIcon.svg"
