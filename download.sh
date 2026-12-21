#!/usr/bin/env bash
# Hephabuntu ISO downloader.
#
# GitHub caps release files at < 2 GiB, so Hephabuntu ISOs ship as split
# parts on GitHub Releases. This script downloads every part for the
# version you choose, verifies SHA256 checksums, and assembles the
# single installable ISO for you:
#
#   curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s
#                                           # ^ pick your version from the menu
#   curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 26
#                                           # ^ or pass a version directly
#   ./download.sh 24                    # from a clone of this repo, too
#   ./download.sh 22 --tag v1.0         # specific release tag (default: v1.0)
#   ./download.sh 24 -o ~/Downloads/hephabuntu-24.0.iso
#   ./download.sh 26 --keep-parts       # keep the .part* files afterwards
#
# Works with bash 3.2+ (incl. stock macOS) and GNU/BSD userlands.
#
# All versions' files live in the single "Hephabuntu v1.0" GitHub
# Release; this script is the one downloader for every version — you
# pick which one you want. Versions: 18, 20, 22, 24, 26 (18.0 / 18.04
# spellings also accepted). HEPHABUNTU_VERSION env presets the choice.
# Re-running resumes partial downloads and skips a verified ISO.
set -euo pipefail

REPO_SLUG="${HEPHABUNTU_REPO:-bAN0NYM0US/Hephabuntu}"
VERSION_RAW="${HEPHABUNTU_VERSION:-}"; TAG=""; OUT=""; KEEP_PARTS=0; LATEST=0

usage() {
  echo "usage: download.sh [VERSION] [--tag TAG] [--latest] [-o OUTPUT] [--keep-parts]"
  echo "  VERSION   18 | 20 | 22 | 24 | 26 (or 18.0, 18.04, ...)"
  echo "            omitted: pick from the interactive menu (terminal only)"
  echo "  --tag     Release tag (default: v1.0, the unified Hephabuntu release)"
  echo "  --latest  Use the latest Release instead of tag v1.0"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) TAG="${2:?--tag needs a value}"; shift 2 ;;
    --latest) LATEST=1; shift ;;
    -o|--output) OUT="${2:?--output needs a value}"; shift 2 ;;
    --keep-parts) KEEP_PARTS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) VERSION_RAW="$1"; shift ;;
  esac
done

# Map any accepted spelling to the release-facing version X.0 (used in
# the ISO/asset filenames inside the unified v1.0 Release). The
# installed OS itself only ever says "Hephabuntu XX" — no suffix.
case "$VERSION_RAW" in
  ""|latest) RELVER="" ;;
  18|18.0|18.04) RELVER="18.0" ;;
  20|20.0|20.04) RELVER="20.0" ;;
  22|22.0|22.04) RELVER="22.0" ;;
  24|24.0|24.04) RELVER="24.0" ;;
  26|26.0|26.04) RELVER="26.0" ;;
  *) echo "unsupported version: $VERSION_RAW (use 18, 20, 22, 24 or 26)" >&2; exit 2 ;;
esac

command -v python3 >/dev/null 2>&1 || { echo "error: python3 is required (to read the GitHub Release API)" >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "error: curl is required" >&2; exit 1; }

# Portable SHA256 (GNU coreutils sha256sum, else BSD/macOS shasum).
sha256_of() { # sha256_of <file> -> hex digest
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}';
  else shasum -a 256 "$1" | awk '{print $1}'; fi
}
check_parts() { # check_parts <dir> <sumsfile> -> verify inside dir
  if command -v sha256sum >/dev/null 2>&1; then (cd "$1" && sha256sum -c "$2");
  else (cd "$1" && shasum -a 256 -c "$2"); fi
}

if [[ -n "${HEPHABUNTU_RELEASE_API:-}" ]]; then
  API_URL="$HEPHABUNTU_RELEASE_API"
elif [[ -n "$TAG" ]]; then
  API_URL="https://api.github.com/repos/$REPO_SLUG/releases/tags/$TAG"
elif [[ "$LATEST" == 1 ]]; then
  API_URL="https://api.github.com/repos/$REPO_SLUG/releases/latest"
else
  # One unified Release holds every version's files.
  API_URL="https://api.github.com/repos/$REPO_SLUG/releases/tags/v1.0"
fi

TMPDIR_DL="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_DL"' EXIT
echo "Fetching release info from $API_URL ..."
curl -fsSL -H "User-Agent: hephabuntu-download" -o "$TMPDIR_DL/release.json" "$API_URL"

# Asset listing as "name<TAB>url" lines.
python3 - "$TMPDIR_DL/release.json" > "$TMPDIR_DL/assets.tsv" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    rel = json.load(f)
for a in rel.get("assets", []):
    print(f"{a['name']}\t{a['browser_download_url']}")
PY

declare -a NAMES=() URLS=()
while IFS=$'\t' read -r n u; do
  [[ -n "$n" ]] || continue
  NAMES+=("$n"); URLS+=("$u")
done < "$TMPDIR_DL/assets.tsv"
[[ ${#NAMES[@]} -gt 0 ]] || { echo "error: release has no assets (was a release published yet?)" >&2; exit 1; }

asset_url() { # asset_url <exact-name> -> url or empty
  local i
  for i in "${!NAMES[@]}"; do [[ "${NAMES[$i]}" == "$1" ]] && { echo "${URLS[$i]}"; return 0; }; done
  return 1
}

# ---- pick a version if none was given: interactive menu when possible
if [[ -z "$RELVER" ]]; then
  declare -a FOUND=()
  for n in "${NAMES[@]}"; do
    if [[ "$n" =~ ^hephabuntu-([0-9]+\.[0-9]+)-desktop-amd64\.iso\.part00$ ]]; then
      FOUND+=("${BASH_REMATCH[1]}")
    fi
  done
  [[ ${#FOUND[@]} -gt 0 ]] || { echo "error: no hephabuntu-*.iso.part00 assets found in release" >&2; exit 1; }
  sorted_found=()
  while IFS= read -r v; do [[ -n "$v" ]] && sorted_found+=("$v"); done < <(printf '%s\n' "${FOUND[@]}" | sort -u -t. -k1,1n)
  FOUND=("${sorted_found[@]}")
  if [[ ${#FOUND[@]} -eq 1 ]]; then
    RELVER="${FOUND[0]}"
  elif { true </dev/tty; } 2>/dev/null; then
    # Interactive pick. NOTE: in `curl | bash` mode stdin is the script
    # pipe, so the menu goes to stderr and the answer is read from the
    # terminal (/dev/tty) — never from stdin.
    {
      echo "Available Hephabuntu versions in this release:"
      for i in "${!FOUND[@]}"; do printf '  %d) Hephabuntu %s\n' "$((i+1))" "${FOUND[$i]%%.*}"; done
    } >&2
    while :; do
      printf 'Select a version (number above, or type e.g. 26): ' >&2
      IFS= read -r choice </dev/tty || { echo "error: no selection made" >&2; exit 2; }
      choice="${choice//[[:space:]]/}"
      if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#FOUND[@]} )); then
        RELVER="${FOUND[choice-1]}"; break
      fi
      norm="${choice%%.*}"
      for v in "${FOUND[@]}"; do
        if [[ "${v%%.*}" == "$norm" ]]; then RELVER="$v"; break 2; fi
      done
      echo "Invalid choice: '$choice' — pick a number above or a listed version." >&2
    done
  else
    echo "error: multiple ISO versions in this release (${FOUND[*]}); specify one:" >&2
    echo "  $0 26   # or 24, 22, 20, 18 (or set HEPHABUNTU_VERSION=26)" >&2
    exit 2
  fi
fi

ISO_BASE="hephabuntu-$RELVER-desktop-amd64.iso"
[[ -n "$OUT" ]] || OUT="./$ISO_BASE"
OUT_DIR="$(dirname "$OUT")"
PARTS_DIR="$OUT_DIR/.hephabuntu-parts-$RELVER"
mkdir -p "$OUT_DIR" "$PARTS_DIR"

# ---- checksum files (prefer version-specific names, fall back to generic)
FULL_SUMS=""; PARTS_SUMS=""
for cand in "SHA256SUMS-$ISO_BASE.txt" "SHA256SUMS.txt"; do
  if url="$(asset_url "$cand")"; then FULL_SUMS="$cand"; FULL_SUMS_URL="$url"; break; fi
done
for cand in "SHA256SUMS-$ISO_BASE.parts.txt" "SHA256SUMS-parts.txt"; do
  if url="$(asset_url "$cand")"; then PARTS_SUMS="$cand"; PARTS_SUMS_URL="$url"; break; fi
done

expected_sha=""
if [[ -n "$FULL_SUMS" ]]; then
  echo "Downloading $FULL_SUMS ..."
  curl -fsSL -o "$PARTS_DIR/$FULL_SUMS" "$FULL_SUMS_URL"
  expected_sha="$(awk -v f="$ISO_BASE" '$2=="*"f || $2==f {print $1}' "$PARTS_DIR/$FULL_SUMS")"
fi

# Already have a verified ISO? Done.
if [[ -s "$OUT" && -n "$expected_sha" ]]; then
  actual_sha="$(sha256_of "$OUT")"
  if [[ "$actual_sha" == "$expected_sha" ]]; then
    echo "Already downloaded and verified: $OUT"
    exit 0
  fi
  echo "Existing $OUT failed verification; re-downloading..."
  rm -f "$OUT"
fi

# ---- collect + download parts (resumable)
declare -a PART_NAMES=() PART_URLS=()
for i in "${!NAMES[@]}"; do
  case "${NAMES[$i]}" in
    "$ISO_BASE".part*) PART_NAMES+=("${NAMES[$i]}"); PART_URLS+=("${URLS[$i]}") ;;
  esac
done
# sort by name (part00, part01, ... covers the assembly order)
sorted_parts=()
while IFS= read -r p; do [[ -n "$p" ]] && sorted_parts+=("$p"); done < <(printf '%s\n' "${PART_NAMES[@]}" | sort)
PART_NAMES=("${sorted_parts[@]}")
[[ ${#PART_NAMES[@]} -gt 0 ]] || { echo "error: no $ISO_BASE.part* assets in release" >&2; exit 1; }

fetch() { # url dest  (aria2 multi-connection when available, else resumable curl)
  if command -v aria2c >/dev/null 2>&1; then
    aria2c -c -x8 -s8 -k1M --file-allocation=none --auto-file-renaming=false \
      -d "$(dirname "$2")" -o "$(basename "$2")" "$1" >/dev/null
  else
    curl -L --fail --retry 3 --retry-delay 3 -C - -o "$2" "$1"
  fi
}

for i in "${!PART_NAMES[@]}"; do
  name="${PART_NAMES[$i]}"
  # recover the matching URL for this part name
  url=""
  for j in "${!NAMES[@]}"; do [[ "${NAMES[$j]}" == "$name" ]] && url="${URLS[$j]}"; done
  echo "[$((i+1))/${#PART_NAMES[@]}] $name"
  fetch "$url" "$PARTS_DIR/$name"
done

if [[ -n "$PARTS_SUMS" ]]; then
  echo "Verifying parts against $PARTS_SUMS ..."
  curl -fsSL -o "$PARTS_DIR/$PARTS_SUMS" "$PARTS_SUMS_URL"
  check_parts "$PARTS_DIR" "$PARTS_SUMS"
fi

# ---- assemble + verify the single ISO
TMP_OUT="$OUT.tmp"
echo "Assembling $OUT from ${#PART_NAMES[@]} parts ..."
PART_PATHS=("${PART_NAMES[@]/#/$PARTS_DIR/}")
cat "${PART_PATHS[@]}" > "$TMP_OUT"
if [[ -n "$FULL_SUMS" && -z "$expected_sha" ]]; then
  echo "warning: no checksum entry for $ISO_BASE in $FULL_SUMS; skipping full-ISO verification" >&2
fi
if [[ -n "$expected_sha" ]]; then
  actual_sha="$(sha256_of "$TMP_OUT")"
  if [[ "$actual_sha" != "$expected_sha" ]]; then
    echo "error: assembled ISO SHA256 mismatch" >&2
    echo "  expected $expected_sha" >&2
    echo "  actual   $actual_sha" >&2
    echo "  left assembled file at $TMP_OUT and parts in $PARTS_DIR for inspection" >&2
    exit 1
  fi
  echo "SHA256 verified: $actual_sha"
fi
mv "$TMP_OUT" "$OUT"

# ---- optional compatibility sheet (best effort)
COMPAT_ASSET="hephabuntu-$RELVER-compatibility.tsv"
if url="$(asset_url "$COMPAT_ASSET")"; then
  curl -fsSL -o "$OUT_DIR/$COMPAT_ASSET" "$url" 2>/dev/null || true
fi

if [[ "$KEEP_PARTS" -ne 1 ]]; then
  rm -rf "$PARTS_DIR"
else
  echo "Parts kept in $PARTS_DIR"
fi
out_size=$(wc -c < "$OUT"); out_size="${out_size//[[:space:]]/}"
echo "Done: $OUT ($out_size bytes)"
echo "Flash it with Rufus (Windows) or balenaEtcher (macOS/Linux), or: sudo dd if=$OUT of=/dev/sdX bs=4M status=progress"
