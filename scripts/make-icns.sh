#!/bin/sh
set -eu

source=$1
destination=$2
artwork_temp=$(mktemp -d -t devpreviews-artwork)
trap 'rm -rf "$artwork_temp"' EXIT
iconset="$artwork_temp/App.iconset"
mkdir "$iconset"

for size in 16 32 128 256 512; do
    scale=$((size * 2))
    /usr/bin/sips -z "$size" "$size" "$source" \
        --out "$iconset/icon_${size}x${size}.png" >/dev/null
    /usr/bin/sips -z "$scale" "$scale" "$source" \
        --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done

/usr/bin/iconutil --convert icns --output "$destination" "$iconset"
