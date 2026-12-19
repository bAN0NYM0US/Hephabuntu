#!/usr/bin/env bash
# Build every Hephabuntu revision sequentially (18.04, 20.04, 22.04, 24.04,
# 26.04). One version failing never aborts the rest; results land in
# output/BUILD-SUMMARY.txt. Run download-isos.sh first.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_ROOT="${HEPHABUNTU_WORK:-$SCRIPT_DIR/../Hephabuntu-build-work}"
mkdir -p "$WORK_ROOT/output"
SUMMARY="$WORK_ROOT/output/BUILD-SUMMARY.txt"
: > "$SUMMARY"
for v in 18.04 20.04 22.04 24.04 26.04; do
  echo "===== Hephabuntu ${v%%.*} (Ubuntu $v) $(date -Is) =====" | tee -a "$SUMMARY"
  if "$SCRIPT_DIR/build-iso.sh" "$v" "$@" >>"$WORK_ROOT/output/build-$v.log" 2>&1; then
    iso="$WORK_ROOT/output/hephabuntu-$v-desktop-amd64.iso"
    echo "OK  $v  $(stat -c%s "$iso" 2>/dev/null || echo '?') bytes  $(date -Is)" >> "$SUMMARY"
  else
    echo "FAILED $v — see output/build-$v.log" >> "$SUMMARY"
  fi
done
{
  echo "# Hephabuntu generated compatibility (per ISO, from customize.sh)"
  echo
  for v in 18.04 20.04 22.04 24.04 26.04; do
    echo "## Ubuntu $v (Hephabuntu ${v%%.*})"
    echo
    if [[ -s "$WORK_ROOT/output/hephabuntu-$v-compatibility.tsv" ]]; then
      echo '```tsv'
      cat "$WORK_ROOT/output/hephabuntu-$v-compatibility.tsv"
      echo '```'
    else
      echo "_not built in this run_"
    fi
    echo
  done
} > "$WORK_ROOT/output/COMPATIBILITY-GENERATED.md"
echo "===== summary ====="; cat "$SUMMARY"
