#!/usr/bin/env bash
# Prepare a built ISO for a GitHub Release on a free account.
#
# GitHub Releases: unlimited total size + bandwidth, <=1000 assets,
# but every file must be < 2 GiB. Stock 24.04/26.04 ISOs are already
# 6.25/6.48 GB, so custom ISOs are split into 1800 MiB parts:
#
#   ./release-split.sh ../Hephabuntu-build-work/output/hephabuntu-24.04-desktop-amd64.iso
#
# Upload the .partNN files + SHA256SUMS.txt to the Release. Users reassemble:
#   cat hephabuntu-24.04-desktop-amd64.iso.part* > hephabuntu-24.04-desktop-amd64.iso
#   sha256sum -c SHA256SUMS.txt   (entry for the reassembled ISO)
set -euo pipefail
ISO="${1:?usage: release-split.sh <built.iso>}"
[[ -s "$ISO" ]] || { echo "missing/empty: $ISO" >&2; exit 1; }
base="$(basename "$ISO")"
outdir="$(dirname "$ISO")/release-parts/$base"
mkdir -p "$outdir"
split -b 1800M -d -a 2 "$ISO" "$outdir/$base.part"
( cd "$outdir" && sha256sum "$base".part* > SHA256SUMS-parts.txt \
  && sha256sum "$ISO" | sed "s#.*/##" > SHA256SUMS.txt )
cat > "$outdir/REASSEMBLE.txt" <<EOF
Hephabuntu release parts for $base
===================================
GitHub caps release files at <2 GiB, so this ISO ships split into 1800 MiB parts.
Reassemble in this directory:
  cat ${base}.part* > ${base}
Verify:
  sha256sum -c SHA256SUMS.txt
Then flash/write ${base} as usual (Rufus / balenaEtcher / dd).
EOF
echo "Parts written to $outdir"
ls -lh "$outdir"; cat "$outdir/SHA256SUMS.txt"
