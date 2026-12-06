#!/bin/bash
# photo-upscale: enlarge and sharpen photos 100% locally with the open-source Upscayl engine
# (upscayl-bin, Real-ESRGAN), without installing the Upscayl app, without an account. macOS and Linux
# (Windows: upscale.ps1, same behaviour).
# Usage: upscale.sh [--which-gpu] [--fast] [--model standard|high-fidelity|lite] [--tta|--no-tta] [--gpu N]
#                   [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
# First run downloads the engine and the AI model once (checked against fixed SHA-256 hashes).
# When the computer has several graphics chips, the most powerful one is used explicitly; on a strong
# graphics chip (dedicated GPU or Apple silicon) a single photo also gets the extra-accurate TTA mode.
# Never overwrites a file, never deletes anything.
set -euo pipefail

ENGINE_TAG="20251207-174704"
MODELS_COMMIT="e1aeaf1217b6061b4212b87c9fd421984f73e437"
HOME_DIR="${PHOTO_UPSCALE_HOME:-$HOME/.local/share/photo-upscale}"
ENGINE_DIR="$HOME_DIR/engine-$ENGINE_TAG"
MODELS_DIR="$HOME_DIR/models"

MODEL="upscayl-standard-4x"; SCALE=4; FORMAT=""; TTA="auto"; GPU=""; WHICH=no
while [ $# -gt 0 ]; do
  case "$1" in
    --fast) MODEL="upscayl-lite-4x"; shift ;;
    --model)
      case "${2:-}" in
        standard) MODEL="upscayl-standard-4x" ;; high-fidelity) MODEL="high-fidelity-4x" ;; lite) MODEL="upscayl-lite-4x" ;;
        *) echo "model must be standard, high-fidelity or lite" >&2; exit 2 ;;
      esac; shift 2 ;;
    --tta) TTA="on"; shift ;;
    --no-tta) TTA="off"; shift ;;
    --gpu) GPU="${2:-}"; shift 2 ;;
    --which-gpu) WHICH=yes; shift ;;
    --scale) SCALE="${2:-}"; shift 2 ;;
    --format) FORMAT="${2:-}"; shift 2 ;;
    -h|--help) sed -n 2,10p "$0"; exit 0 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || [ "$WHICH" = yes ] || { echo "Usage: upscale.sh [--fast] [--model standard|high-fidelity|lite] [--tta|--no-tta] [--gpu N] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]" >&2; exit 2; }
case "$SCALE" in 2|3|4) ;; *) echo "scale must be 2, 3 or 4" >&2; exit 2 ;; esac
case "$FORMAT" in ""|jpg|png|webp) ;; *) echo "format must be jpg, png or webp" >&2; exit 2 ;; esac
case "$GPU" in ""|[0-9]|[0-9][0-9]) ;; *) echo "gpu must be a number (0, 1, ...)" >&2; exit 2 ;; esac
INPUT="${1:-}"; [ "$WHICH" = yes ] || [ -e "$INPUT" ] || { echo "Not found: $INPUT" >&2; exit 2; }

sha_of() { if command -v shasum >/dev/null; then shasum -a 256 "$1" | cut -d' ' -f1; else sha256sum "$1" | cut -d' ' -f1; fi; }
fetch() { # url dest expected_sha
  local tmp="$2.part"
  curl -fL --retry 2 --proto '=https' -o "$tmp" "$1"
  local got; got="$(sha_of "$tmp")"
  if [ "$got" != "$3" ]; then mv "$tmp" "$2.rejected"; echo "Checksum mismatch for $(basename "$2"): download refused." >&2; exit 3; fi
  mv "$tmp" "$2"
}

case "$(uname -s)" in
  Darwin) OS=macos; ZIP_SHA=277419791281a56eae0c739c70120b974d7267cf7c2de8e86dc09798d4b314db ;;
  Linux)  OS=linux; ZIP_SHA=a9fab3c770b62f2b7a35d8d6d61eb4e8b3aef79128b665c919d080b85a2292f2 ;;
  *) echo "On Windows, use scripts/upscale.ps1." >&2; exit 4 ;;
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
    high-fidelity-4x.bin) echo 8a135402b4f39286121b76abb47601a6b7b7e8d4f3e999a5aaa45ed277824fb4 ;;
    high-fidelity-4x.param) echo 4576ed5c2fc5fa250d3c3d585ef02248f26abdfc1867088078f501fe71e5d61e ;;
  esac
}
for f in "$MODEL.bin" "$MODEL.param"; do
  if [ ! -f "$MODELS_DIR/$f" ]; then
    echo "Downloading the AI model $f (once)..."
    fetch "https://raw.githubusercontent.com/upscayl/upscayl/$MODELS_COMMIT/resources/models/$f" "$MODELS_DIR/$f" "$(model_sha "$f")"
  fi
done

# --- Graphics chips: listed once with a 16x16 test image, then the strongest one is picked. ----------
# Score: 0 software renderer (never picked when a real chip exists), 1 integrated or virtual-machine chip,
# 2 dedicated GPU or Apple silicon.
gpu_score() {
  case "$1" in
    *llvmpipe*|*SwiftShader*|*lavapipe*) echo 0 ;;
    *Paravirtual*|*VMware*|*VirtualBox*|*virtio*|*Intel*|*UHD*|*Iris*|*"Radeon(TM) Graphics"*|*"Radeon Graphics"*|*"Vega "[0-9]*" Graphics"*) echo 1 ;;
    *) echo 2 ;;
  esac
}
GPU_LIST="$HOME_DIR/gpus-$ENGINE_TAG.txt"
if [ ! -s "$GPU_LIST" ]; then
  mkdir -p "$HOME_DIR/probe"
  printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAFklEQVR42mNoSAkgCTGMahjVMHw1AADuqTQQYa2YMwAAAABJRU5ErkJggg==' \
    | base64 --decode > "$HOME_DIR/probe/probe.png" 2>/dev/null || true
  { "$BIN" -i "$HOME_DIR/probe/probe.png" -o "$HOME_DIR/probe/probe-out.png" -m "$MODELS_DIR" -n "$MODEL" -s 2 2>&1 || true; } \
    | sed -n 's/^\[\([0-9][0-9]*\) \([^]]*\)\].*/\1|\2/p' | sort -u > "$GPU_LIST"
fi
BEST_ID=""; BEST_NAME=""; BEST_SCORE=-1; COUNT=0
while IFS='|' read -r id name; do
  [ -n "$id" ] || continue
  COUNT=$((COUNT + 1)); s=$(gpu_score "$name")
  if [ "$s" -gt "$BEST_SCORE" ]; then BEST_SCORE=$s; BEST_ID=$id; BEST_NAME=$name; fi
done < "$GPU_LIST"
if [ "$COUNT" -eq 0 ]; then
  echo "No usable graphics chip (Vulkan) was found: the upscaling engine needs one and has no CPU mode." >&2
  echo "Update the graphics driver, or use a computer with a graphics chip (every Mac, most PCs)." >&2
  exit 5
fi
if [ "$WHICH" = yes ]; then
  echo "graphics chips found: $COUNT; chosen: ${GPU:-$BEST_ID} ($BEST_NAME), strong: $([ "$BEST_SCORE" -ge 2 ] && echo yes || echo no)"
  exit 0
fi
ARGS=(-m "$MODELS_DIR" -n "$MODEL" -s "$SCALE")
if [ -n "$GPU" ]; then ARGS+=(-g "$GPU")
elif [ "$COUNT" -ge 2 ] && [ -n "$BEST_ID" ]; then ARGS+=(-g "$BEST_ID"); echo "Using graphics chip $BEST_ID: $BEST_NAME"; fi
if [ "$TTA" = on ] || { [ "$TTA" = auto ] && [ "$BEST_SCORE" -ge 2 ] && [ -f "$INPUT" ] && [ "$MODEL" != "upscayl-lite-4x" ]; }; then
  ARGS+=(-x); echo "Extra-accurate mode (TTA) on: about 6 to 8 times slower (--no-tta to skip it)."
fi
[ -n "$FORMAT" ] && ARGS+=(-f "$FORMAT")

# --- Output: next to the input, in an "upscaled" folder, never over an existing file. ---------------
free_name() { # first path among base+ext, base-2+ext, base-3+ext... that does not exist yet
  local base="$1" ext="$2" n=2 p
  p="$base$ext"
  while [ -e "$p" ]; do p="$base-$n$ext"; n=$((n + 1)); done
  printf '%s' "$p"
}
if [ $# -ge 2 ]; then OUT="$2"; elif [ -d "$INPUT" ]; then OUT="${INPUT%/}/upscaled"; else OUT="$(dirname "$INPUT")/upscaled"; fi
if [ -d "$INPUT" ]; then
  # The engine names the files itself: a folder that already holds results gets a fresh sibling (upscaled-2...).
  if [ -d "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then OUT="$(free_name "${OUT%/}" "")"; fi
  mkdir -p "$OUT"
  "$BIN" -i "$INPUT" -o "$OUT" "${ARGS[@]}"
else
  mkdir -p "$OUT"
  name="$(basename "${INPUT%.*}")"; ext="${FORMAT:-${INPUT##*.}}"
  OUT="$(free_name "$OUT/$name-x$SCALE" ".$ext")"
  "$BIN" -i "$INPUT" -o "$OUT" "${ARGS[@]}"
fi
echo "Done: $OUT"
