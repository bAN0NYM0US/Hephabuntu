#!/usr/bin/env bash
# Download official Ubuntu Desktop ISOs for every Hephabuntu revision and
# verify them against the official SHA256SUMS from the same mirror.
# Stock ISOs are never committed to git; they live in the work directory.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${1:-$REPO_ROOT/../Hephabuntu-build-work}"
ISO_DIR="$WORK_DIR/isos"
mkdir -p "$ISO_DIR"

# version|filename|mirror-base
ENTRIES=(
  "18.04|ubuntu-18.04.6-desktop-amd64.iso|https://releases.ubuntu.com/18.04"
  "20.04|ubuntu-20.04.6-desktop-amd64.iso|https://releases.ubuntu.com/20.04"
  "22.04|ubuntu-22.04.5-desktop-amd64.iso|https://releases.ubuntu.com/22.04"
  "24.04|ubuntu-24.04.5.1-desktop-amd64.iso|https://releases.ubuntu.com/24.04"
  "26.04|ubuntu-26.04.1-desktop-amd64.iso|https://releases.ubuntu.com/26.04"
)

fetch() { # url dest  (resumable; aria2 multi-connection when available)
  local dir base
  dir="$(dirname "$2")"; base="$(basename "$2")"
  if command -v aria2c >/dev/null 2>&1; then
    # 16 connections: many mirrors/ISPs shape single-connection transfers.
    aria2c -x16 -s16 -k1M --continue=true --file-allocation=none \
      --auto-file-renaming=false -d "$dir" -o "$base" "$1"
  else
    curl -L --fail --retry 5 --retry-delay 5 -C - -o "$2" "$1"
  fi
}

for entry in "${ENTRIES[@]}"; do
  IFS='|' read -r ver file base <<<"$entry"
  dest="$ISO_DIR/$file"
  sums="$ISO_DIR/SHA256SUMS-$ver"
  echo "== Hephabuntu ${ver%.*} <- Ubuntu $ver ($file)"
  curl -sL --fail -o "$sums" "$base/SHA256SUMS"
  expected="$(awk -v f="$file" '$2=="*"f || $2==f {print $1}' "$sums")"
  [[ -n "$expected" ]] || { echo "ERROR: no checksum for $file in $sums" >&2; exit 1; }
  if [[ -s "$dest" ]] && [[ "$(sha256sum "$dest" | awk '{print $1}')" == "$expected" ]]; then
    echo "   already complete and verified, skipping"
    continue
  fi
  fetch "$base/$file" "$dest" || {
    # EOL releases eventually move to old-releases.ubuntu.com
    alt="https://old-releases.ubuntu.com/releases/$ver/$file"
    echo "   primary failed, trying $alt"
    fetch "$alt" "$dest"
  }
  actual="$(sha256sum "$dest" | awk '{print $1}')"
  if [[ "$expected" != "$actual" ]]; then
    echo "ERROR: SHA256 mismatch for $file" >&2
    echo "  expected $expected" >&2; echo "  actual   $actual" >&2; exit 1
  fi
  echo "   OK sha256=$actual size=$(stat -c%s "$dest")"
done
echo "All stock ISOs downloaded and verified in $ISO_DIR"
