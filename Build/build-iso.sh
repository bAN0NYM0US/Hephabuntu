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
#   docker   one persistent privileged builder container does
#            unsquash/chroot/squash (used where sudo is unavailable, e.g.
#            CI/agent shells with a Docker daemon). The rootfs lives on
#            the container's local filesystem — bind-mounted host dirs
#            (virtiofs) cannot preserve uid/gid ownership or device
#            nodes. All packages come from the rootfs's own apt sources.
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
# Docker method: ONE persistent privileged builder container per build.
# The rootfs lives on the container's local filesystem (/build/rootfs):
# a bind-mounted host directory cannot preserve uid/gid ownership or
# device nodes (Docker Desktop virtiofs), which unsquashfs/mksquashfs
# require. Only small outputs and the finished squashfs image (single
# files) cross the bind mount at /work.
CONTAINER="hephabuntu-build-$MAJOR"
start_docker_builder() {
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
  docker run -d --privileged --name "$CONTAINER" \
    -v "$WORK_ROOT:/work" -v "$REPO_ROOT:/repo:ro" \
    -e UBUNTU_VERSION="$VERSION" -e MAJOR="$MAJOR" "$HELPER_IMAGE" sleep infinity >/dev/null
  trap 'docker rm -f "$CONTAINER" >/dev/null 2>&1 || true' EXIT
  docker exec "$CONTAINER" bash -c \
    'apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq squashfs-tools >/dev/null 2>&1; mkdir -p /build'
}
run_root() {
  case "$METHOD" in
    sudo)    sudo "$@" ;;
    docker)  docker exec "$CONTAINER" "$@" ;;
    unshare) unshare -rmpf "$@" ;;
  esac
}
docker_wrap() { # docker_wrap <bash -c payload; /build/rootfs is the rootfs>
  run_root bash -c "$1"
}

# Clean the previous extract (may be root-owned when METHOD=docker/sudo).
case "$METHOD" in
  docker) docker run --rm --privileged -v "$WORK_ROOT:/work" "$HELPER_IMAGE" rm -rf \
      "/work/extract-$MAJOR/rootfs" "/work/extract-$MAJOR/iso" \
      "/work/extract-$MAJOR/new-squashfs.img" "/work/extract-$MAJOR/minimal.squashfs.new" "/work/extract-$MAJOR/minimal.standard.live.squashfs.new" "/work/extract-$MAJOR/live-rootfs" \
      "/work/extract-$MAJOR/filesystem.manifest" "/work/extract-$MAJOR/filesystem.size" 2>/dev/null || true ;;
  sudo)   sudo rm -rf "$EXTRACT" "$ROOTFS" "$WORK/new-squashfs.img" "$WORK/minimal.squashfs.new" "$WORK/minimal.standard.live.squashfs.new" "$WORK/live-rootfs" "$WORK/filesystem.manifest" "$WORK/filesystem.size" ;;
  *)      rm -rf "$EXTRACT" "$ROOTFS" "$WORK/new-squashfs.img" "$WORK/minimal.squashfs.new" "$WORK/minimal.standard.live.squashfs.new" "$WORK/live-rootfs" "$WORK/filesystem.manifest" "$WORK/filesystem.size" || true ;;
esac
# Read-only ISO extracts (444/555) defeat container-side rm under Docker
# Desktop uid mapping; as their host owner, chmod+rm always works.
chmod -R u+w "$EXTRACT" "$ROOTFS" 2>/dev/null || true
rm -rf "$EXTRACT" "$ROOTFS" "$WORK/new-squashfs.img" "$WORK/minimal.squashfs.new" \
       "$WORK/minimal.standard.live.squashfs.new" "$WORK/live-rootfs" \
       "$WORK/filesystem.manifest" "$WORK/filesystem.size" 2>/dev/null || true
mkdir -p "$EXTRACT" "$ROOTFS"

# ------------------------------------------------------------------- extract
[[ "$METHOD" == docker ]] && start_docker_builder
echo "-- extracting ISO"
xorriso -osirrox on -indev "$STOCK_ISO" -extract / "$EXTRACT" >/dev/null 2>&1

# Casper layout: legacy ISOs (<=22.04) carry one filesystem.squashfs;
# newer ISOs (24.04+) carry layered minimal/standard/live squashfs images
# described by casper/install-sources.yaml. For layered images we follow
# Cubic's proven scheme: the customized root is minimal+standard merged
# (the installed system, without the live layer), packed as the new
# minimal.squashfs, with minimal.standard.squashfs replaced by a symlink
# to it; the live layer is carried over untouched.
if [[ -f "$EXTRACT/casper/filesystem.squashfs" ]]; then
  LAYOUT=legacy; LAYER_IMGS=("$EXTRACT/casper/filesystem.squashfs")
elif [[ -f "$EXTRACT/casper/minimal.squashfs" && -f "$EXTRACT/casper/minimal.standard.squashfs" ]]; then
  LAYOUT=layered; LAYER_IMGS=("$EXTRACT/casper/minimal.squashfs" "$EXTRACT/casper/minimal.standard.squashfs")
else
  echo "ERROR: unknown casper layout in $ISO_FILE:" >&2; ls "$EXTRACT/casper" >&2; exit 1
fi
echo "-- casper layout: $LAYOUT (${#LAYER_IMGS[@]} image(s) merged into the customized root)"

if [[ "$METHOD" == docker ]]; then
  echo "-- unsquashfs (docker, preserves ownership)"
  # Unsquash returns non-zero on a handful of benign inode errors in
  # delta layers (hardlinks into the base layer, whiteout devices);
  # Cubic merges the same way (extract delta to a temp dir, then merge
  # over the base). Errors are therefore non-fatal here, guarded by a
  # sanity check on the merged rootfs instead of the exit code.
  if [[ "$LAYOUT" == layered ]]; then
    docker_wrap "
      unsquashfs -f -ignore-errors -d /build/rootfs /work/extract-$MAJOR/iso/casper/minimal.squashfs || true
      unsquashfs -f -ignore-errors -d /build/temp-standard /work/extract-$MAJOR/iso/casper/minimal.standard.squashfs || true
      cp -a /build/temp-standard/. /build/rootfs/ || true
      rm -rf /build/temp-standard
      test -f /build/rootfs/etc/os-release && test -f /build/rootfs/var/lib/dpkg/status
    "
  else
    docker_wrap "unsquashfs -f -ignore-errors -d /build/rootfs /work/extract-$MAJOR/iso/casper/filesystem.squashfs || true; test -f /build/rootfs/etc/os-release"
  fi
else
  echo "-- unsquashfs"
  for img in "${LAYER_IMGS[@]}"; do
    if [[ "$METHOD" == sudo ]]; then sudo unsquashfs -f -ignore-errors -d "$ROOTFS" "$img" >/dev/null || true
    else unshare -rm unsquashfs -f -ignore-errors -d "$ROOTFS" "$img" >/dev/null 2>&1 \
           || unsquashfs -f -ignore-errors -d "$ROOTFS" "$img" >/dev/null || true; fi
  done
  [[ -f "$ROOTFS/etc/os-release" ]] || { echo "ERROR: merged rootfs has no /etc/os-release" >&2; exit 1; }
fi

# Copy the customization payload + repo assets into the rootfs.
if [[ "$METHOD" == docker ]]; then
  # Rootfs is root-owned on the host under the docker method; copy from
  # inside the helper container (/repo is the repo bind-mounted read-only).
  docker_wrap "
    set -e
    mkdir -p /build/rootfs/tmp/hephabuntu-build/assets
    cp /repo/Build/customize.sh /build/rootfs/tmp/hephabuntu-build/customize.sh
    chmod +x /build/rootfs/tmp/hephabuntu-build/customize.sh
    for f in hu_wallpaper.png hu_logo.png fastfetch_ascii.txt; do
      [ -f /repo/\$f ] && cp /repo/\$f /build/rootfs/tmp/hephabuntu-build/assets/\$f || true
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

# Layered ISOs: the installer in the live session is a snap
# (ubuntu-desktop-bootstrap), so snapd must exist in the LIVE layer
# even though customize.sh purges it from the installed root. Snapshot
# the stock snapd package files + seed into the live rootfs now,
# before customization removes them from the installed root.
if [[ "$LAYOUT" == layered && "$METHOD" == docker ]]; then
  echo "-- snapshotting snapd into live layer (docker)"
  docker_wrap "
    unsquashfs -f -ignore-errors -d /build/live-rootfs /work/extract-$MAJOR/iso/casper/minimal.standard.live.squashfs || true
    if [ -f /build/rootfs/var/lib/dpkg/info/snapd.list ]; then
      while IFS= read -r p; do
        [ -e \"/build/rootfs\$p\" ] || [ -L \"/build/rootfs\$p\" ] || continue
        [ -d \"/build/rootfs\$p\" ] && [ ! -L \"/build/rootfs\$p\" ] && continue
        mkdir -p \"/build/live-rootfs\$(dirname \"\$p\")\"
        cp -a \"/build/rootfs\$p\" \"/build/live-rootfs\$p\" || true
      done < /build/rootfs/var/lib/dpkg/info/snapd.list
    fi
    # Enablement links are created by deb-systemd-helper, not shipped in
    # the deb, so they are absent from snapd.list — copy them explicitly.
    for d in /etc/systemd/system/*.wants /etc/systemd/user/*.wants /var/lib/systemd/deb-systemd-helper-enabled/*.wants /var/lib/systemd/deb-systemd-user-helper-enabled/*.wants; do
      [ -d \"/build/rootfs\$d\" ] || continue
      for f in \"/build/rootfs\$d\"/snapd.*; do
        [ -e \"\$f\" ] || [ -L \"\$f\" ] || continue
        rel=\"\${f#/build/rootfs}\"
        mkdir -p \"/build/live-rootfs\$(dirname \"\$rel\")\"
        cp -a \"\$f\" \"/build/live-rootfs\$rel\" || true
      done
    done
    # Seeded snap blobs live in the base layer's /var/lib/snapd/snaps
    # (the live snapd state references them there); customize purges
    # snapd from the installed root, so copy the blobs into the live layer.
    mkdir -p /build/live-rootfs/var/lib/snapd/snaps
    [ -d /build/rootfs/var/lib/snapd/snaps ] && cp -a /build/rootfs/var/lib/snapd/snaps/. /build/live-rootfs/var/lib/snapd/snaps/ || true
    # /snap mountpoints and current->rev symlinks live only in the base
    # layer (customize removes /snap from the installed root); snap
    # binaries resolve their ELF interpreter through
    # /snap/core24/current/lib64/ld-linux, so copy the whole tree in.
    mkdir -p /build/live-rootfs/snap
    [ -d /build/rootfs/snap ] && cp -a /build/rootfs/snap/. /build/live-rootfs/snap/ || true
    # subiquity-server can exhaust its default restart burst before the
    # core24 snap (its binaries' ELF interpreter) has mounted; order it
    # after that mount and give it a generous restart window.
    mkdir -p /build/live-rootfs/etc/systemd/system/snap.ubuntu-desktop-bootstrap.subiquity-server.service.d
    printf '[Unit]\nAfter=snap-core24-1643.mount\nWants=snap-core24-1643.mount\nStartLimitIntervalSec=300\nStartLimitBurst=60\n\n[Service]\nRestartSec=5s\n' > /build/live-rootfs/etc/systemd/system/snap.ubuntu-desktop-bootstrap.subiquity-server.service.d/override.conf
    # Merge snap blobs/assertions only: the live seed.yaml (which lists
    # the installer snap) must never be overwritten by the base seed.yaml.
    mkdir -p /build/live-rootfs/var/lib/snapd/seed/snaps /build/live-rootfs/var/lib/snapd/seed/assertions
    [ -d /build/rootfs/var/lib/snapd/seed/snaps ] && cp -a /build/rootfs/var/lib/snapd/seed/snaps/. /build/live-rootfs/var/lib/snapd/seed/snaps/ || true
    [ -d /build/rootfs/var/lib/snapd/seed/assertions ] && cp -a /build/rootfs/var/lib/snapd/seed/assertions/. /build/live-rootfs/var/lib/snapd/seed/assertions/ || true
    test -x /build/live-rootfs/usr/bin/snap
  "
elif [[ "$LAYOUT" == layered && "$METHOD" == sudo ]]; then
  echo "-- snapshotting snapd into live layer (sudo)"
  mkdir -p "$WORK/live-rootfs"
  sudo unsquashfs -f -ignore-errors -d "$WORK/live-rootfs" "$EXTRACT/casper/minimal.standard.live.squashfs" >/dev/null || true
  if [[ -f "$ROOTFS/var/lib/dpkg/info/snapd.list" ]]; then
    while IFS= read -r p; do
      [[ -e "$ROOTFS$p" || -L "$ROOTFS$p" ]] || continue
      [[ -d "$ROOTFS$p" && ! -L "$ROOTFS$p" ]] && continue
      sudo mkdir -p "$WORK/live-rootfs$(dirname "$p")"
      sudo cp -a "$ROOTFS$p" "$WORK/live-rootfs$p" || true
    done < "$ROOTFS/var/lib/dpkg/info/snapd.list"
  fi
  # Enablement links are helper-created, not in snapd.list — copy explicitly.
  for d in "$ROOTFS"/etc/systemd/system/*.wants "$ROOTFS"/etc/systemd/user/*.wants \
           "$ROOTFS"/var/lib/systemd/deb-systemd-helper-enabled/*.wants \
           "$ROOTFS"/var/lib/systemd/deb-systemd-user-helper-enabled/*.wants; do
    [[ -d "$d" ]] || continue
    for f in "$d"/snapd.*; do
      [[ -e "$f" || -L "$f" ]] || continue
      rel="${f#$ROOTFS}"
      sudo mkdir -p "$WORK/live-rootfs$(dirname "$rel")"
      sudo cp -a "$f" "$WORK/live-rootfs$rel" || true
    done
  done
  sudo mkdir -p "$WORK/live-rootfs/var/lib/snapd/snaps"
  [[ -d "$ROOTFS/var/lib/snapd/snaps" ]] && sudo cp -a "$ROOTFS/var/lib/snapd/snaps/." "$WORK/live-rootfs/var/lib/snapd/snaps/" || true
  sudo mkdir -p "$WORK/live-rootfs/snap"
  [[ -d "$ROOTFS/snap" ]] && sudo cp -a "$ROOTFS/snap/." "$WORK/live-rootfs/snap/" || true
  sudo mkdir -p "$WORK/live-rootfs/etc/systemd/system/snap.ubuntu-desktop-bootstrap.subiquity-server.service.d"
  printf '[Unit]\nAfter=snap-core24-1643.mount\nWants=snap-core24-1643.mount\nStartLimitIntervalSec=300\nStartLimitBurst=60\n\n[Service]\nRestartSec=5s\n' | sudo tee "$WORK/live-rootfs/etc/systemd/system/snap.ubuntu-desktop-bootstrap.subiquity-server.service.d/override.conf" >/dev/null
  sudo mkdir -p "$WORK/live-rootfs/var/lib/snapd/seed/snaps" "$WORK/live-rootfs/var/lib/snapd/seed/assertions"
  [[ -d "$ROOTFS/var/lib/snapd/seed/snaps" ]] && sudo cp -a "$ROOTFS/var/lib/snapd/seed/snaps/." "$WORK/live-rootfs/var/lib/snapd/seed/snaps/" || true
  [[ -d "$ROOTFS/var/lib/snapd/seed/assertions" ]] && sudo cp -a "$ROOTFS/var/lib/snapd/seed/assertions/." "$WORK/live-rootfs/var/lib/snapd/seed/assertions/" || true
fi

# ------------------------------------------------------------------ customize
echo "-- customizing rootfs (this is the long step)"
CUSTOMIZE_ENV="UBUNTU_VERSION=$VERSION HEPHABUNTU_CHROOT_SRC=/tmp/hephabuntu-build HEPHABUNTU_ISO_BUILD=1 \
  STRICT=${STRICT:-0} INSTALL_AI_TOOLS=${INSTALL_AI_TOOLS:-0} \
  INSTALL_DOCKER_DESKTOP=${INSTALL_DOCKER_DESKTOP:-0}"
if [[ "$METHOD" == docker ]]; then
  docker_wrap "
    set -e
    mount -t proc proc /build/rootfs/proc
    mount --bind /sys /build/rootfs/sys
    mount --bind /dev /build/rootfs/dev
    cp /etc/resolv.conf /build/rootfs/etc/resolv.conf
    chroot /build/rootfs /usr/bin/env $CUSTOMIZE_ENV STRATA_INSTALL_CMD='${STRATA_INSTALL_CMD:-}' HERMES_INSTALL_CMD='${HERMES_INSTALL_CMD:-}' OPENCODE_INSTALL_CMD='${OPENCODE_INSTALL_CMD:-}' /bin/bash /tmp/hephabuntu-build/customize.sh
    umount -R /build/rootfs/dev 2>/dev/null || true
    umount /build/rootfs/sys 2>/dev/null || true
    umount /build/rootfs/proc 2>/dev/null || true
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
if [[ "$METHOD" == docker ]]; then
  docker_wrap "cp /build/rootfs/opt/hephabuntu/compatibility.tsv /work/output/hephabuntu-$VERSION-compatibility.tsv 2>/dev/null || true"
fi
for cand in "$ROOTFS/opt/hephabuntu/compatibility.tsv"; do
  [[ -f "$cand" ]] && cp "$cand" "$WORK_ROOT/output/hephabuntu-$VERSION-compatibility.tsv" 2>/dev/null || true
done

# ---------------------------------------------------------------------- pack
echo "-- re-squashing"
PACK_IMG="$WORK/new-squashfs.img"
[[ "$LAYOUT" == layered ]] && PACK_IMG="$WORK/minimal.squashfs.new"
if [[ "$METHOD" == docker ]]; then
  docker_wrap "
    set -e
    umount -R /build/rootfs/dev 2>/dev/null || true
    umount /build/rootfs/sys 2>/dev/null || true
    umount /build/rootfs/proc 2>/dev/null || true
    rm -rf /build/rootfs/tmp/hephabuntu-build
    rm -f /build/rootfs/etc/resolv.conf
    ln -s ../run/systemd/resolve/stub-resolv.conf /build/rootfs/etc/resolv.conf
    chroot /build/rootfs dpkg-query -W -f='\${binary:Package} \${Version}\n' > /work/extract-$MAJOR/filesystem.manifest || true
    du -sb /build/rootfs | awk '{print \$1}' > /work/extract-$MAJOR/filesystem.size
    mkdir -p /build/rootfs/proc /build/rootfs/sys
    mksquashfs /build/rootfs /work/extract-$MAJOR/$(basename "$PACK_IMG") -noappend -comp xz -b 1048576 -no-progress
    [ ! -d /build/live-rootfs ] || { mkdir -p /build/live-rootfs/proc /build/live-rootfs/sys; mksquashfs /build/live-rootfs /work/extract-$MAJOR/minimal.standard.live.squashfs.new -noappend -comp xz -b 1048576 -no-progress; }
  "
else
  SNAP() { if [[ "$METHOD" == sudo ]]; then sudo "$@"; else "$@"; fi; }
  if [[ "$METHOD" == sudo ]]; then
    sudo rm -rf "$ROOTFS/tmp/hephabuntu-build"
    sudo rm -f "$ROOTFS/etc/resolv.conf"
    sudo ln -s ../run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"
  else
    unshare -rm bash -c "rm -rf '$ROOTFS/tmp/hephabuntu-build'; rm -f '$ROOTFS/etc/resolv.conf'; ln -s ../run/systemd/resolve/stub-resolv.conf '$ROOTFS/etc/resolv.conf'" 2>/dev/null || true
  fi
  SNAP bash -c "chroot '$ROOTFS' dpkg-query -W -f='\${binary:Package} \${Version}\n' > '$WORK/filesystem.manifest' || true"
  SNAP bash -c "du -sb '$ROOTFS' | awk '{print \$1}' > '$WORK/filesystem.size'" || echo 0 > "$WORK/filesystem.size"
  SNAP mkdir -p "$ROOTFS/proc" "$ROOTFS/sys"
  if [[ "$METHOD" == sudo ]]; then sudo mksquashfs "$ROOTFS" "$PACK_IMG" -noappend -comp xz -b 1048576 -no-progress
  else unshare -rm mksquashfs "$ROOTFS" "$PACK_IMG" -noappend -comp xz -b 1048576 -no-progress; fi
  if [[ "$LAYOUT" == layered && "$METHOD" == sudo && -d "$WORK/live-rootfs" ]]; then
    sudo mkdir -p "$WORK/live-rootfs/proc" "$WORK/live-rootfs/sys"
    sudo mksquashfs "$WORK/live-rootfs" "$WORK/minimal.standard.live.squashfs.new" -noappend -comp xz -b 1048576 -no-progress
  fi
fi
[[ -s "$WORK/filesystem.manifest" ]] || cp "$EXTRACT/casper/filesystem.manifest" "$WORK/filesystem.manifest" 2>/dev/null || true
[[ -s "$WORK/filesystem.size" ]] || echo 0 > "$WORK/filesystem.size"

# Layered ISOs: replace install-sources.yaml with a single-source config
# based on the minimal source (Cubic's approach). Keeping the stock file
# makes the installer pick the enhanced-secureboot variation, whose
# fsimage we deliberately do not ship.
if [[ "$LAYOUT" == layered ]]; then
  echo "-- rewriting install-sources.yaml (single minimal source)"
  if python3 -c 'import yaml' 2>/dev/null; then
    python3 - "$EXTRACT/casper/install-sources.yaml" "$WORK/install-sources.yaml" "$WORK/filesystem.size" "Hephabuntu $MAJOR" <<'PY'
import sys, yaml
src, dst, sizefile, pretty = sys.argv[1:5]
with open(src) as f:
    data = yaml.safe_load(f)
sources = data["sources"] if isinstance(data, dict) else data
minimal = next((s for s in sources if s.get("path") == "minimal.squashfs"), sources[0])
new = {
    "default": True,
    "description": {"en": pretty},
    "id": minimal.get("id", "ubuntu-desktop-minimal"),
    "locale_support": "none",
    "name": {"en": pretty},
    "path": "minimal.squashfs",
    "size": int(open(sizefile).read().strip()),
    "type": minimal.get("type", "fsimage-layered"),
    "variant": minimal.get("variant", "desktop"),
}
out = dict(data, sources=[new]) if isinstance(data, dict) else [new]
with open(dst, "w") as f:
    yaml.safe_dump(out, f, sort_keys=False)
PY
  else
    echo "   WARN: python3-yaml unavailable, keeping stock install-sources.yaml" >&2
    cp "$EXTRACT/casper/install-sources.yaml" "$WORK/install-sources.yaml"
  fi
fi

# Boot-menu labels: Ubuntu -> Hephabuntu XX (best effort, per-ISO layout).
for cfg in "$EXTRACT/boot/grub/grub.cfg" "$EXTRACT/isolinux/txt.cfg" "$EXTRACT/boot/grub/loopback.cfg"; do
  if [[ -f "$cfg" ]]; then
    chmod u+w "$cfg" "$(dirname "$cfg")" 2>/dev/null || true
    # Capitalized titles only: lowercase 'ubuntu' occurs in paths/kernel
    # tokens (e.g. file=/cdrom/preseed/ubuntu.seed) that must not change.
    sed -i "s/Ubuntu/Hephabuntu $MAJOR/g" "$cfg" || true
  fi
done

# -------------------------------------------------------------------- repack
echo "-- repacking ISO (xorriso modify-in-place preserves boot entries)"
[[ -f "$EXTRACT/boot/grub/grub.cfg" ]] && BOOTMAPS=( -map "$EXTRACT/boot/grub/grub.cfg" /boot/grub/grub.cfg ) || BOOTMAPS=()
[[ -f "$EXTRACT/isolinux/txt.cfg" ]] && BOOTMAPS+=( -map "$EXTRACT/isolinux/txt.cfg" /isolinux/txt.cfg )
rm -f "$OUT_ISO"
if [[ "$LAYOUT" == layered ]]; then
  # Cubic-style layering: new minimal.squashfs = customized installed root,
  # minimal.standard.squashfs -> symlink to it, live layer + its manifest
  # carried over, all other layer/language/enhanced images dropped.
  # NOTE: xorriso multi-argument commands (-rm, -boot_image) consume all
  # following tokens as their parameters unless terminated with `--`.
  RMPATHS=()
  for f in "$EXTRACT"/casper/minimal*; do
    [[ -f "$f" ]] || continue
    case "$(basename "$f")" in
      minimal.standard.live.manifest) ;;
      minimal.standard.live.squashfs) [[ "$METHOD" != unshare ]] && RMPATHS+=( "/casper/$(basename "$f")" ) ;;
      *) RMPATHS+=( "/casper/$(basename "$f")" ) ;;
    esac
  done
  XARGS=( -boot_image isolinux keep -- -boot_image any replay -- )
  [[ ${#RMPATHS[@]} -gt 0 ]] && XARGS+=( -rm "${RMPATHS[@]}" -- )
  LIVEMAP=()
  [[ "$METHOD" != unshare ]] && LIVEMAP=( -map "$WORK/minimal.standard.live.squashfs.new" /casper/minimal.standard.live.squashfs )
  XARGS+=( "${BOOTMAPS[@]}"
           -map "$PACK_IMG" /casper/minimal.squashfs
           "${LIVEMAP[@]}"
           -lns minimal.squashfs /casper/minimal.standard.squashfs
           -map "$WORK/filesystem.manifest" /casper/filesystem.manifest
           -map "$WORK/filesystem.size" /casper/filesystem.size
           -map "$WORK/install-sources.yaml" /casper/install-sources.yaml
           -commit )
  xorriso -indev "$STOCK_ISO" -outdev "$OUT_ISO" "${XARGS[@]}" 2>&1 | tail -5
else
  MAPS=()
  # A stale signature for the replaced image must not ship.
  [[ -f "$EXTRACT/casper/filesystem.squashfs.gpg" ]] && MAPS+=( -rm /casper/filesystem.squashfs.gpg -- )
  MAPS+=( -map "$PACK_IMG" /casper/filesystem.squashfs
          -map "$WORK/filesystem.manifest" /casper/filesystem.manifest
          -map "$WORK/filesystem.size" /casper/filesystem.size )
  xorriso -indev "$STOCK_ISO" -outdev "$OUT_ISO" \
    -boot_image isolinux keep -- -boot_image any replay -- \
    "${MAPS[@]}" "${BOOTMAPS[@]}" -commit 2>&1 | tail -5
fi

( cd "$WORK_ROOT/output" && sha256sum "$(basename "$OUT_ISO")" > "$(basename "$OUT_ISO").sha256" )
ls -lh "$OUT_ISO"
echo "BUILT $OUT_ISO"
echo "Next: vm-test/vm-test.sh $VERSION   then release-split.sh"
