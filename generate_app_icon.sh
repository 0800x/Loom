#!/usr/bin/env bash
# Generates the Loom launcher icon set from scratch (original artwork).
# Concept: frosted glass tile on a deep green gradient, holding a plain-weave
# "loom" monogram — two white warp threads crossed by two coral weft threads
# (over-under interlace). Brand coral #F4A28C is kept from the old mark.
# Requires: ImageMagick (convert), python3 (iOS slot sizes).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
RES="$ROOT/apps/loom/android/app/src/main/res"
IOS="$ROOT/apps/loom/ios/Runner/Assets.xcassets/AppIcon.appiconset"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

S=1024
# Geometry (1024 canvas): glass tile 168..856 r150; weave crossings at
# 400/624; band stroke 72 with round caps; thread lines span 312..712.
W1=400; W2=624          # warp (vertical) x positions
F1=400; F2=624          # weft (horizontal) y positions
BAND=72; LN0=312; LN1=712
# Redrawn over-segments (horizontal, covering the crossed warp ±62):
# bottom weft passes OVER left warp; top weft passes OVER right warp.

CORAL='#F4A28C'

echo "1/4 building master ${S}x${S} ..."
# Background: deep green, soft top-left glow, gentle bottom shade.
convert -size ${S}x${S} xc:'#0C241E' \
  \( -size ${S}x${S} xc:none -fill '#1E5A49' \
     -draw "circle 340,260 340,1000" -blur 0x160 \) -compose Over -composite \
  \( -size ${S}x${S} xc:none -fill 'rgba(0,0,0,0.38)' \
     -draw "rectangle 0,780 ${S},${S}" -blur 0x90 \) -compose Over -composite \
  "$WORK/bg.png"

# Glass tile + sheen + weave on a transparent layer, then a drop shadow.
convert -size ${S}x${S} xc:none \
  -fill 'rgba(255,255,255,0.13)' -stroke 'rgba(255,255,255,0.32)' -strokewidth 4 \
  -draw "roundrectangle 168,168 856,856 150,150" \
  -stroke 'rgba(255,255,255,0.10)' -strokewidth 3 \
  -draw "roundrectangle 184,184 840,840 136,136" \
  -stroke none \
  \( -size ${S}x${S} gradient:'rgba(255,255,255,0.10)-rgba(255,255,255,0)' \
     \( -size ${S}x${S} xc:none -fill white \
        -draw "roundrectangle 168,168 856,856 150,150" \) \
     -compose DstIn -composite \) \
  -compose Over -composite \
  -draw "stroke-linecap round stroke-width ${BAND} \
    stroke ${CORAL} \
    line ${LN0},${F2} ${LN1},${F2} \
    line ${LN0},${F1} ${LN1},${F1} \
    stroke rgba(255,255,255,0.96) \
    line ${W1},${LN0} ${W1},${LN1} \
    line ${W2},${LN0} ${W2},${LN1} \
    stroke ${CORAL} \
    line 338,${F2} 462,${F2} \
    line 562,${F1} 686,${F1}" \
  "$WORK/tile.png"

# Soft drop shadow (offset down) under the tile silhouette, then compose.
convert -size ${S}x${S} xc:'rgba(3,10,8,0.55)' \
  \( -size ${S}x${S} xc:none -fill white \
     -draw "roundrectangle 168,194 856,882 150,150" -blur 0x36 \) \
  -compose DstIn -composite \
  "$WORK/shadow.png"
convert "$WORK/bg.png" "$WORK/shadow.png" -compose Over -composite \
  "$WORK/tile.png" -compose Over -composite \
  "$WORK/master.png"

echo "2/4 android legacy mipmaps ..."
for spec in "mdpi 48" "hdpi 72" "xhdpi 96" "xxhdpi 144" "xxxhdpi 192"; do
  set -- $spec
  convert "$WORK/master.png" -filter Lanczos -resize "$2x$2" -depth 8 \
    "$RES/mipmap-$1/ic_launcher.png"
done

echo "3/4 ios appiconset ..."
python3 - "$WORK/master.png" "$IOS" <<'PY'
import json, os, subprocess, sys
master, out = sys.argv[1], sys.argv[2]
with open(os.path.join(out, "Contents.json")) as fh:
    slots = json.load(fh)["images"]
for slot in slots:
    size = float(slot["size"].split("x")[0])
    scale = int(slot["scale"][0])
    px = round(size * scale)
    subprocess.run(
        ["convert", master, "-filter", "Lanczos", "-resize", f"{px}x{px}", "-depth", "8",
         os.path.join(out, slot["filename"])],
        check=True,
    )
print(f"  {len(slots)} ios slots written")
PY

convert "$WORK/master.png" -depth 8 /tmp/loom_icon_master.png
echo "4/4 master copied to /tmp/loom_icon_master.png"
