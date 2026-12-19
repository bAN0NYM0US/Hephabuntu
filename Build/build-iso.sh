#!/usr/bin/env bash
# Build one Hephabuntu ISO from its official Ubuntu Desktop ISO.
#
#   ./build-iso.sh 24.04 [--method sudo|docker|unshare]
#
# Pipeline: extract ISO -> unsquash casper/filesystem.squashfs ->
# chroot-run customize.sh -> re-squash -> xorriso-modify the stock ISO
# in place (bootloaders/UEFI entries preserved, only the squashfs,
# manifest, size and boot-menu labels are replaced).
#
# Methods (auto-detected in this order when --method is omitted):
#   sudo     canonical path for a normal workstation (needs your password)
#   docker   privileged container does unsquash/chroot/squash (used where
#            sudo is unavailable, e.g. CI/agent shells with a Docker daemon).
#            Container only supplies tools/mounts; all packages come from
#            the extracted rootfs's own apt sources inside the chroot.
#   unshare  user-namespace fallback (ownership of system files may degrade)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORK_ROOT="${HEPHABUNTU_WORK:-$REPO_ROOT/../Hephabuntu-build-work}"
source "$SCRIPT_DIR/config/versions.conf"

VERSION="${1:?usage: build-iso.sh <Ubuntu version, e.g. 24.04> [--method sudo|docker|unshare]}"
METHOD="auto"
if [[ "${2:-}" == --method && -n "${3:-}" ]]; then METHOD="$3"
elif [[ -n "${2:-}" && "${2:-}" != --method ]]; then METHOD="$2"; fi
case "$METHOD" in
  auto)
    if sudo -n true 2>/dev/null; then METHOD=sudo
    elif docker info >/dev/null 2>&1; then METHOD=docker
    else METHOD=unshare; fi ;;
esac

ENTRY="" ; for e in "${UBUNTU_VERSIONS[@]}"; do [[ "$e" == "$VERSION|"* ]] && ENTRY="$e"; done
[[ -n "$ENTRY" ]] || { echo "unknown version $VERSION (see config/versions.conf)" >&2; exit 1; }
IFS='|' read -r _VER MAJOR ISO_FILE _BASE DOCKER_IMAGE <<<"$ENTRY"
OUT_ISO="$WORK_ROOT/output/hephabuntu-$VERSION-desktop-amd64.iso"
WORK="$WORK_ROOT/extract-$MAJOR"; ROOTFS="$WORK/rootfs"; EXTRACT="$WORK/iso"
mkdir -p "$WORK_ROOT/output" "$WORK"
STOCK_ISO="$WORK_ROOT/isos/$ISO_FILE"
[[ -s "$STOCK_ISO" ]] || { echo "missing $STOCK_ISO — run download-isos.sh first" >&2; exit 1; }

echo "== Hephabuntu $MAJOR ($VERSION) method=$METHOD work=$WORK"

# The docker helper container only supplies tools/mounts (squashfs-tools,
# mount, chroot) — a currently-supported Ubuntu image is used for every
# target revision, including EOL ones whose own archives have moved.
HELPER_IMAGE="${HEPHABUNTU_HELPER_IMAGE:-ubuntu:noble}"
if [[ "$METHOD" == docker ]]; then
  if ! docker image inspect "$HELPER_IMAGE" >/dev/null 2>&1; then
    docker pull "$HELPER_IMAGE" >/dev/null 2>&1 || { HELPER_IMAGE=ubuntu:latest; docker pull "$HELPER_IMAGE"; }
  fi
  echo "-- docker helper image: $HELPER_IMAGE"
fi

# --------------------------------------------------------------- root runner
# run_root <host-side command...> — executes with the privileges the chosen
# method needs, against paths under $WORK (bind-mounted as /work for docker).
run_root() {
  case "$METHOD" in
    sudo)    sudo "$@" ;;
    docker)  docker run --rm --privileged -v "$WORK_ROOT:/work" -v "$REPO_ROOT:/repo:ro" \
               -e UBUNTU_VERSION="$VERSION" -e MAJOR="$MAJOR" "$HELPER_IMAGE" "$@" ;;
    unshare) unshare -rmpf "$@" ;;
  esac
}
docker_wrap() { # docker_wrap <bash -c payload using /work/...>
  # Stock ubuntu images lack squashfs-tools; install it in the throwaway
  # helper container (all package work for the target happens in its chroot).
  run_root bash -c "apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq squashfs-tools >/dev/null 2>&1; $1"
}

# Clean the previous extract (may be root-owned when METHOD=docker/sudo).
case "$METHOD" in
  docker) docker run --rm -v "$WORK_ROOT:/work" "$HELPER_IMAGE" rm -rf \
      "/work/extract-$MAJOR/rootfs" "/work/extract-$MAJOR/iso" \
      "/work/extract-$MAJOR/new-squashfs.img" \
      "/work/extract-$MAJOR/filesystem.manifest" "/work/extract-$MAJOR/filesystem.size" ;;
  sudo)   sudo rm -rf "$EXTRACT" "$ROOTFS" "$WORK/new-squashfs.img" "$WORK/filesystem.manifest" "$WORK/filesystem.size" ;;
  *)      rm -rf "$EXTRACT" "$ROOTFS" "$WORK/new-squashfs.img" "$WORK/filesystem.manifest" "$WORK/filesystem.size" || true ;;
esac
mkdir -p "$EXTRACT" "$ROOTFS"

# ------------------------------------------------------------------- extract
echo "-- extracting ISO"
xorriso -osirrox on -indev "$STOCK_ISO" -extract / "$EXTRACT" >/dev/null 2>&1

if [[ "$METHOD" == docker ]]; then
  echo "-- unsquashfs (docker, preserves ownership)"
  docker_wrap "unsquashfs -f -d /work/extract-$MAJOR/rootfs /work/extract-$MAJOR/iso/casper/filesystem.squashfs"
else
  echo "-- unsquashfs"
  if [[ "$METHOD" == sudo ]]; then sudo unsquashfs -f -d "$ROOTFS" "$EXTRACT/casper/filesystem.squashfs" >/dev/null
  else unshare -rm unsquashfs -f -d "$ROOTFS" "$EXTRACT/casper/filesystem.squashfs" >/dev/null 2>&1 \
         || unsquashfs -f -d "$ROOTFS" "$EXTRACT/casper/filesystem.squashfs" >/dev/null; fi
fi

# Copy the customization payload + repo assets into the rootfs.
if [[ "$METHOD" == docker ]]; then
  # Rootfs is root-owned on the host under the docker method; copy from
  # inside the helper container (/repo is the repo bind-mounted read-only).
  docker_wrap "
    set -e
    mkdir -p /work/extract-$MAJOR/rootfs/tmp/hephabuntu-build/assets
    cp /repo/Build/customize.sh /work/extract-$MAJOR/rootfs/tmp/hephabuntu-build/customize.sh
    chmod +x /work/extract-$MAJOR/rootfs/tmp/hephabuntu-build/customize.sh
    for f in hu_wallpaper.png hu_logo.png fastfetch_ascii.txt; do
      [ -f /repo/\$f ] && cp /repo/\$f /work/extract-$MAJOR/rootfs/tmp/hephabuntu-build/assets/\$f || true
    done
  "
else
  DST="$ROOTFS/tmp/hephabuntu-build"
  if [[ "$METHOD" == sudo ]]; then
    sudo mkdir -p "$DST/assets"; sudo cp "$SCRIPT_DIR/customize.sh" "$DST/customize.sh"; sudo chmod +x "$DST/customize.sh"
    for f in hu_wallpaper.png hu_logo.png fastfetch_ascii.txt; do
      [[ -f "$REPO_ROOT/$f" ]] && sudo cp "$REPO_ROOT/$f" "$DST/assets/$f" || true
    done
  else
    mkdir -p "$DST/assets"
    cp "$SCRIPT_DIR/customize.sh" "$DST/customize.sh"; chmod +x "$DST/customize.sh" || true
    for f in hu_wallpaper.png hu_logo.png fastfetch_ascii.txt; do
      [[ -f "$REPO_ROOT/$f" ]] && cp "$REPO_ROOT/$f" "$DST/assets/$f" || true
    done
  fi
fi

# ------------------------------------------------------------------ customize
echo "-- customizing rootfs (this is the long step)"
CUSTOMIZE_ENV="UBUNTU_VERSION=$VERSION HEPHABUNTU_CHROOT_SRC=/tmp/hephabuntu-build \
  STRICT=${STRICT:-0} INSTALL_AI_TOOLS=${INSTALL_AI_TOOLS:-0} \
  INSTALL_DOCKER_DESKTOP=${INSTALL_DOCKER_DESKTOP:-0}"
if [[ "$METHOD" == docker ]]; then
  docker_wrap "
    set -e
    mount -t proc proc /work/extract-$MAJOR/rootfs/proc
    mount --bind /sys /work/extract-$MAJOR/rootfs/sys
    mount --bind /dev /work/extract-$MAJOR/rootfs/dev
    cp /etc/resolv.conf /work/extract-$MAJOR/rootfs/etc/resolv.conf
    chroot /work/extract-$MAJOR/rootfs /usr/bin/env $CUSTOMIZE_ENV STRATA_INSTALL_CMD='${STRATA_INSTALL_CMD:-}' HERMES_INSTALL_CMD='${HERMES_INSTALL_CMD:-}' OPENCODE_INSTALL_CMD='${OPENCODE_INSTALL_CMD:-}' /bin/bash /tmp/hephabuntu-build/customize.sh
  " 2>&1 | tee "$WORK_ROOT/output/hephabuntu-$VERSION-customize.log"
elif [[ "$METHOD" == sudo ]]; then
  sudo cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
  sudo mount -t proc proc "$ROOTFS/proc"; sudo mount --bind /sys "$ROOTFS/sys"; sudo mount --bind /dev "$ROOTFS/dev"
  sudo chroot "$ROOTFS" /usr/bin/env $CUSTOMIZE_ENV /bin/bash /tmp/hephabuntu-build/customize.sh 2>&1 | tee "$WORK_ROOT/output/hephabuntu-$VERSION-customize.log"
  sudo umount "$ROOTFS/dev" "$ROOTFS/sys" "$ROOTFS/proc" || true
else
  unshare -rmpf bash -c "
    set -e
    mount -t proc proc '$ROOTFS/proc'; mount --bind /sys '$ROOTFS/sys'; mount --bind /dev '$ROOTFS/dev'
    cp /etc/resolv.conf '$ROOTFS/etc/resolv.conf'
    chroot '$ROOTFS' /usr/bin/env $CUSTOMIZE_ENV /bin/bash /tmp/hephabuntu-build/customize.sh
  " 2>&1 | tee "$WORK_ROOT/output/hephabuntu-$VERSION-customize.log"
fi

# Compatibility matrix out of the rootfs (best readable copy).
for cand in "$ROOTFS/opt/hephabuntu/compatibility.tsv"; do
  [[ -f "$cand" ]] && cp "$cand" "$WORK_ROOT/output/hephabuntu-$VERSION-compatibility.tsv" 2>/dev/null || true
done

# ---------------------------------------------------------------------- pack
echo "-- re-squashing"
if [[ "$METHOD" == docker ]]; then
  docker_wrap "
    set -e
    chroot /work/extract-$MAJOR/rootfs dpkg-query -W -f='\${binary:Package} \${Version}\n' > /work/extract-$MAJOR/filesystem.manifest || true
    du -sb /work/extract-$MAJOR/rootfs | awk '{print $1}' > /work/extract-$MAJOR/filesystem.size
    mksquashfs /work/extract-$MAJOR/rootfs /work/extract-$MAJOR/new-squashfs.img -noappend -comp xz -b 1048576 -no-progress
  "
else
  SNAP() { if [[ "$METHOD" == sudo ]]; then sudo "$@"; else "$@"; fi; }
  SNAP bash -c "chroot '$ROOTFS' dpkg-query -W -f='\${binary:Package} \${Version}\n' > '$WORK/filesystem.manifest' || true"
  SNAP bash -c "du -sb '$ROOTFS' | awk '{print \$1}' > '$WORK/filesystem.size'" || echo 0 > "$WORK/filesystem.size"
  if [[ "$METHOD" == sudo ]]; then sudo mksquashfs "$ROOTFS" "$WORK/new-squashfs.img" -noappend -comp xz -b 1048576 -no-progress
  else unshare -rm mksquashfs "$ROOTFS" "$WORK/new-squashfs.img" -noappend -comp xz -b 1048576 -no-progress; fi
fi
[[ -s "$WORK/filesystem.manifest" ]] || cp "$EXTRACT/casper/filesystem.manifest" "$WORK/filesystem.manifest" 2>/dev/null || true
[[ -s "$WORK/filesystem.size" ]] || echo 0 > "$WORK/filesystem.size"

# Boot-menu labels: Ubuntu -> Hephabuntu XX (best effort, per-ISO layout).
for cfg in "$EXTRACT/boot/grub/grub.cfg" "$EXTRACT/isolinux/txt.cfg" "$EXTRACT/boot/grub/loopback.cfg"; do
  [[ -f "$cfg" ]] && sed -i "s/Ubuntu/Hephabuntu $MAJOR/g; s/ubuntu/Hephabuntu-$MAJOR/g" "$cfg" || true
done

# -------------------------------------------------------------------- repack
echo "-- repacking ISO (xorriso modify-in-place preserves boot entries)"
MAPS=( -map "$WORK/new-squashfs.img" /casper/filesystem.squashfs
       -map "$WORK/filesystem.manifest" /casper/filesystem.manifest
       -map "$WORK/filesystem.size" /casper/filesystem.size )
[[ -f "$EXTRACT/boot/grub/grub.cfg" ]] && MAPS+=( -map "$EXTRACT/boot/grub/grub.cfg" /boot/grub/grub.cfg )
[[ -f "$EXTRACT/isolinux/txt.cfg" ]] && MAPS+=( -map "$EXTRACT/isolinux/txt.cfg" /isolinux/txt.cfg )
rm -f "$OUT_ISO"
xorriso -indev "$STOCK_ISO" -outdev "$OUT_ISO" \
  -boot_image isolinux system keep -boot_image any replay \
  "${MAPS[@]}" -commit 2>&1 | tail -5

( cd "$WORK_ROOT/output" && sha256sum "$(basename "$OUT_ISO")" > "$(basename "$OUT_ISO").sha256" )
ls -lh "$OUT_ISO"
echo "BUILT $OUT_ISO"
echo "Next: vm-test/vm-test.sh $VERSION   then release-split.sh"
