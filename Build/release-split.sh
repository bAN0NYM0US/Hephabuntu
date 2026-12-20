#!/usr/bin/env bash
# Prepare a built ISO for a GitHub Release on a free account.
#
# GitHub Releases: unlimited total size + bandwidth, <=1000 assets,
# but every file must be < 2 GiB. Stock 24.04/26.04 ISOs are already
# 6.25/6.48 GB, so custom ISOs are split into 1800 MiB parts.
#
# Release naming: one GitHub Release per Ubuntu base, tagged and titled
# "Hephabuntu X.0" (18.0, 20.0, 22.0, 24.0, 26.0) with assets named
# hephabuntu-X.0-desktop-amd64.iso.partNN. The ".0" is release-facing
# only (Release title + assembled ISO filename); the installed OS
# always reports "Hephabuntu XX" (two-digit major, no suffix).
#
#   ./release-split.sh ../Hephabuntu-build-work/output/hephabuntu-18.04-desktop-amd64.iso
#
# Then create the Release and upload the parts + SHA256SUMS* files
# (the script prints the exact gh commands). Users normally just run
# the repo-root downloader, which fetches the parts for the requested
# version, verifies them, and assembles the single ISO:
#   curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
# Manual reassembly also works:
#   cat hephabuntu-18.0-desktop-amd64.iso.part* > hephabuntu-18.0-desktop-amd64.iso
#   sha256sum -c SHA256SUMS.txt   (entry for the reassembled ISO)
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
rm -f "$outdir/$rel_base".part* "$outdir"/SHA256SUMS*.txt "$outdir"/REASSEMBLE.txt
split -b 1800M -d -a 2 "$ISO" "$outdir/$rel_base.part"
isosha="$(sha256sum "$ISO" | awk '{print $1}')"
( cd "$outdir" && sha256sum "$rel_base".part* > "SHA256SUMS-$rel_base.parts.txt" \
  && cp "SHA256SUMS-$rel_base.parts.txt" SHA256SUMS-parts.txt \
  && printf '%s  %s\n' "$isosha" "$rel_base" > "SHA256SUMS-$rel_base.txt" \
  && cp "SHA256SUMS-$rel_base.txt" SHA256SUMS.txt )
# Compatibility sheet, renamed to the release version (download.sh
# fetches it next to the assembled ISO as a convenience).
compat_src="$(dirname "$ISO")/hephabuntu-$uver-compatibility.tsv"
if [[ -s "$compat_src" ]]; then
  cp "$compat_src" "$outdir/hephabuntu-$tag-compatibility.tsv"
fi
cat > "$outdir/REASSEMBLE.txt" <<EOF
Hephabuntu $tag release parts (based on Ubuntu $uver)
================================================================
GitHub caps release files at <2 GiB, so this ISO ships split into 1800 MiB parts.
Easiest: run the downloader from the repo root (it fetches, verifies and
assembles everything for you — you end up with a single ISO):
  curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- $major
Or reassemble manually in this directory:
  cat ${rel_base}.part* > ${rel_base}
Verify:
  sha256sum -c SHA256SUMS.txt
Then flash/write ${rel_base} as usual (Rufus / balenaEtcher / dd).
EOF
echo "Parts written to $outdir"
ls -lh "$outdir"; cat "$outdir/SHA256SUMS-$rel_base.txt"
cat <<EOF

Publish with:
  gh release create $tag --repo bAN0NYM0US/Hephabuntu --title "Hephabuntu $tag" --notes-file <(printf 'Hephabuntu ${tag} — custom Ubuntu ${uver} desktop ISO.\n\nDownload the single ISO with:\n  curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- ${major}\n') "$outdir"/*
EOF
