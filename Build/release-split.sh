#!/usr/bin/env bash
# Prepare a built ISO for a GitHub Release on a free account.
#
# GitHub Releases: unlimited total size + bandwidth, <=1000 assets,
# but every file must be < 2 GiB. Stock 24.04/26.04 ISOs are already
# 6.25/6.48 GB, so custom ISOs are split into 1800 MiB parts.
#
# Release layout: ONE GitHub Release — "Hephabuntu v1.0" (tag v1.0) —
# holds every version's files as assets named
# hephabuntu-X.0-desktop-amd64.iso.partNN (X = 18, 20, 22, 24, 26).
# The ".0" is in the ISO/asset filenames only; the installed OS always
# reports "Hephabuntu XX" (two-digit major, no suffix). Because all
# versions share one Release, checksum files are version-specific
# (SHA256SUMS-hephabuntu-X.0-desktop-amd64.iso.txt) — generic names
# would collide across versions.
#
#   ./release-split.sh ../Hephabuntu-build-work/output/hephabuntu-18.04-desktop-amd64.iso
#
# Then upload this version's files into the unified v1.0 Release
# (the script prints the exact gh commands; create the Release once,
# then `gh release upload` per version). Users normally just run the
# repo-root downloader — the one downloader for all versions, where
# they pick the version (or get a menu) — which fetches that version's
# parts, verifies them, and assembles the single ISO:
#   curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
# Manual reassembly also works:
#   cat hephabuntu-18.0-desktop-amd64.iso.part* > hephabuntu-18.0-desktop-amd64.iso
#   sha256sum -c SHA256SUMS-hephabuntu-18.0-desktop-amd64.iso.txt
set -euo pipefail
ISO="${1:?usage: release-split.sh <built.iso>}"
[[ -s "$ISO" ]] || { echo "missing/empty: $ISO" >&2; exit 1; }
base="$(basename "$ISO")"            # hephabuntu-18.04-desktop-amd64.iso
uver="$(printf '%s' "$base" | sed -E 's/^hephabuntu-([0-9]+\.[0-9]+)-.*/\1/')"
major="${uver%%.*}"                  # 18
tag="$major.0"                       # release tag / advertised version
rel_base="hephabuntu-$tag-desktop-amd64.iso"
outdir="$(dirname "$ISO")/release-parts/$rel_base"
mkdir -p "$outdir"
rm -f "$outdir/$rel_base".part* "$outdir"/SHA256SUMS*.txt "$outdir"/REASSEMBLE*.txt
split -b 1800M -d -a 2 "$ISO" "$outdir/$rel_base.part"
isosha="$(sha256sum "$ISO" | awk '{print $1}')"
( cd "$outdir" && sha256sum "$rel_base".part* > "SHA256SUMS-$rel_base.parts.txt" \
  && printf '%s  %s\n' "$isosha" "$rel_base" > "SHA256SUMS-$rel_base.txt" )
# Compatibility sheet, renamed to the release version (download.sh
# fetches it next to the assembled ISO as a convenience).
compat_src="$(dirname "$ISO")/hephabuntu-$uver-compatibility.tsv"
if [[ -s "$compat_src" ]]; then
  cp "$compat_src" "$outdir/hephabuntu-$tag-compatibility.tsv"
fi
cat > "$outdir/REASSEMBLE-$rel_base.txt" <<EOF
Hephabuntu $tag parts (based on Ubuntu $uver) — inside the unified "Hephabuntu v1.0" Release
===============================================================================================
GitHub caps release files at <2 GiB, so this ISO ships split into 1800 MiB parts.
Easiest: run the one downloader for all versions (pick yours in the menu,
or pass it as an argument) — it fetches, verifies and assembles the single ISO:
  curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- $major
Or reassemble manually in this directory:
  cat ${rel_base}.part* > ${rel_base}
Verify:
  sha256sum -c SHA256SUMS-${rel_base}.txt
Then flash/write ${rel_base} as usual (Rufus / balenaEtcher / dd).
EOF
echo "Parts written to $outdir"
ls -lh "$outdir"; cat "$outdir/SHA256SUMS-$rel_base.txt"
cat <<EOF

Publish into the unified Release (create it once, then upload per version):
  # first version only:
  gh release create v1.0 --repo bAN0NYM0US/Hephabuntu --title "Hephabuntu v1.0" --notes "Hephabuntu v1.0 — Snap-free custom Ubuntu LTS desktop ISOs (18, 20, 22, 24, 26), one per Ubuntu base. Download any version with: curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- <version>  (or run it without a version for a menu)"
  # every version:
  gh release upload v1.0 "$outdir"/*
EOF
