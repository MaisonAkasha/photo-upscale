#!/bin/bash
# photo-upscale: enlarge and sharpen photos 100% locally with the open-source Upscayl engine
# (upscayl-bin, Real-ESRGAN), without installing the Upscayl app, without an account.
# Usage: upscale.sh [--fast] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
# First run downloads the engine and the AI model once (checked against fixed SHA-256 hashes).
set -euo pipefail

ENGINE_TAG="20251207-174704"
MODELS_COMMIT="e1aeaf1217b6061b4212b87c9fd421984f73e437"
HOME_DIR="${PHOTO_UPSCALE_HOME:-$HOME/.local/share/photo-upscale}"
ENGINE_DIR="$HOME_DIR/engine-$ENGINE_TAG"
MODELS_DIR="$HOME_DIR/models"

MODEL="upscayl-standard-4x"; SCALE=4; FORMAT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --fast) MODEL="upscayl-lite-4x"; shift ;;
    --scale) SCALE="$2"; shift 2 ;;
    --format) FORMAT="$2"; shift 2 ;;
    -h|--help) sed -n 2,5p "$0"; exit 0 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || { echo "Usage: upscale.sh [--fast] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]" >&2; exit 2; }
case "$SCALE" in 2|3|4) ;; *) echo "scale must be 2, 3 or 4" >&2; exit 2 ;; esac
INPUT="$1"; [ -e "$INPUT" ] || { echo "Not found: $INPUT" >&2; exit 2; }

sha_of() { if command -v shasum >/dev/null; then shasum -a 256 "$1" | cut -d' ' -f1; else sha256sum "$1" | cut -d' ' -f1; fi; }
fetch() { # url dest expected_sha
  local tmp="$2.part"
  curl -fL --retry 2 -o "$tmp" "$1"
  local got; got="$(sha_of "$tmp")"
  if [ "$got" != "$3" ]; then mv "$tmp" "$2.rejected"; echo "Checksum mismatch for $(basename "$2"): download refused." >&2; exit 3; fi
  mv "$tmp" "$2"
}

case "$(uname -s)" in
  Darwin) OS=macos; ZIP_SHA=277419791281a56eae0c739c70120b974d7267cf7c2de8e86dc09798d4b314db ;;
  Linux)  OS=linux; ZIP_SHA=a9fab3c770b62f2b7a35d8d6d61eb4e8b3aef79128b665c919d080b85a2292f2 ;;
  *) echo "On Windows, follow the PowerShell steps in SKILL.md." >&2; exit 4 ;;
esac

BIN="$ENGINE_DIR/upscayl-bin-$ENGINE_TAG-$OS/upscayl-bin"
if [ ! -x "$BIN" ]; then
  echo "First run: downloading the upscaling engine (once)..."
  mkdir -p "$ENGINE_DIR"
  fetch "https://github.com/upscayl/upscayl-ncnn/releases/download/$ENGINE_TAG/upscayl-bin-$ENGINE_TAG-$OS.zip" "$ENGINE_DIR/engine.zip" "$ZIP_SHA"
  unzip -o -q "$ENGINE_DIR/engine.zip" -d "$ENGINE_DIR"
  chmod +x "$BIN"
fi

mkdir -p "$MODELS_DIR"
model_sha() {
  case "$1" in
    upscayl-standard-4x.bin) echo 713ee713b0353afaa27976f0563a64a5043bd70b9bd8936c2e26e25ebcdbcddf ;;
    upscayl-standard-4x.param) echo 35330ececcea33b6c397a72548e788d5d53becee4734c50b7fada36e89f10a86 ;;
    upscayl-lite-4x.bin) echo 85ee266b632a765a725425ba6a5620c088c8aa2939a03063b2d83b3462724cc1 ;;
    upscayl-lite-4x.param) echo 22174924330297357434ad21ed0af7f4b820008d2a502b492754d130d4142714 ;;
  esac
}
for f in "$MODEL.bin" "$MODEL.param"; do
  if [ ! -f "$MODELS_DIR/$f" ]; then
    echo "Downloading the AI model $f (once)..."
    fetch "https://raw.githubusercontent.com/upscayl/upscayl/$MODELS_COMMIT/resources/models/$f" "$MODELS_DIR/$f" "$(model_sha "$f")"
  fi
done

# Output: next to the input, in an "upscaled" folder, never over the original.
if [ $# -ge 2 ]; then OUT="$2"; elif [ -d "$INPUT" ]; then OUT="${INPUT%/}/upscaled"; else OUT="$(dirname "$INPUT")/upscaled"; fi
mkdir -p "$OUT"
ARGS=(-m "$MODELS_DIR" -n "$MODEL" -s "$SCALE")
[ -n "$FORMAT" ] && ARGS+=(-f "$FORMAT")
if [ -d "$INPUT" ]; then
  "$BIN" -i "$INPUT" -o "$OUT" "${ARGS[@]}"
else
  name="$(basename "${INPUT%.*}")"; ext="${FORMAT:-${INPUT##*.}}"
  "$BIN" -i "$INPUT" -o "$OUT/$name-x$SCALE.$ext" "${ARGS[@]}"
fi
echo "Done: $OUT"
