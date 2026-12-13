#!/bin/sh
# Rebuilds Art/Themes/*.tga and UI/ThemeData.lua from art.html. Needs node, rsvg-convert and
# ImageMagick. Run from anywhere: sh tools/themes/build.sh
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
node "$here/build.js" "$tmp" "$root/UI/ThemeData.lua"
mkdir -p "$root/Art/Themes"
rm -f "$root/Art/Themes/"*.tga
for f in "$tmp"/*.svg; do
  b=$(basename "$f" .svg)
  rsvg-convert "$f" -o "$tmp/$b.png"
  # 32-bit uncompressed TGA with the usual bottom-left origin: every WoW client reads it.
  # (-orient only sets the header flag, so flip the rows to match.)
  magick "$tmp/$b.png" -type TrueColorAlpha -depth 8 -flip -orient BottomLeft -compress None "$root/Art/Themes/$b.tga"
  magick compare -metric AE "$tmp/$b.png" "$root/Art/Themes/$b.tga" null: 2>/dev/null || { echo "bad TGA: $b"; exit 1; }
done
ls "$root/Art/Themes" | wc -l | xargs echo "textures:"
du -sh "$root/Art/Themes"
