#!/usr/bin/env bash
# VM-test a built Hephabuntu ISO in QEMU/KVM.
#
#   ./vm-test.sh 24.04                 # unattended install + SSH smoke test
#   ./vm-test.sh 24.04 --mode live     # boot the live ISO only (180 s)
#
# install mode:
#   Ubuntu >= 24.04  Desktop installer autoinstall via a NoCloud CIDATA seed.
#   Ubuntu <= 22.04  Ubiquity preseed embedded in a test copy of the ISO.
# The test ISO is built by xorriso-modifying the built ISO (boot-config
# kernel params only); the shipped ISO is never touched. A 40 GiB sparse raw
# test disk is created under the work dir and kept for inspection.
# Env: VM_TIMEOUT (default 1800s poll), VM_RAM_MB, VM_CPUS.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WORK_ROOT="${HEPHABUNTU_WORK:-$REPO_ROOT/../Hephabuntu-build-work}"
VERSION="${1:?usage: vm-test.sh <version> [--mode install|live]}"
MODE="install"; [[ "${2:-}" == --mode ]] && MODE="${3:-install}"
MAJOR="${VERSION%%.*}"; PRETTY="Hephabuntu $MAJOR"
ISO="$WORK_ROOT/output/hephabuntu-$VERSION-desktop-amd64.iso"
TEST_DIR="$WORK_ROOT/vm-test-$MAJOR"; mkdir -p "$TEST_DIR/output"
DISK="$TEST_DIR/disk.img"; SERIAL="$TEST_DIR/serial.log"; SMOKE_LOG="$WORK_ROOT/output/vm-test-$VERSION-smoke.log"
[[ -s "$ISO" ]] || { echo "missing $ISO — build it first (build-iso.sh $VERSION)" >&2; exit 1; }
command -v qemu-system-x86_64 >/dev/null || { echo "qemu-system-x86_64 not found (apt install qemu-system-x86)" >&2; exit 1; }

SSHPASS=(sshpass -p ubuntu)
if ! command -v sshpass >/dev/null; then
  # No root needed: download + unpack sshpass locally.
  mkdir -p "$WORK_ROOT/tools"
  (cd "$WORK_ROOT/tools" && apt-get download sshpass >/dev/null 2>&1 && dpkg-deb -x sshpass_*.deb sshpass-root)
  [[ -x "$WORK_ROOT/tools/sshpass-root/usr/bin/sshpass" ]] && SSHPASS=("$WORK_ROOT/tools/sshpass-root/usr/bin/sshpass" -p ubuntu)
fi
SSH_OPTS=(-p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o BatchMode=no -o LogLevel=ERROR)
ssh_guest() { "${SSHPASS[@]}" ssh "${SSH_OPTS[@]}" ubuntu@127.0.0.1 "$@"; }

qemu_pid=""
cleanup() { [[ -n "$qemu_pid" ]] && kill "$qemu_pid" 2>/dev/null; wait "$qemu_pid" 2>/dev/null; }
trap cleanup EXIT

start_qemu() { # <iso> [extra cdrom seed iso] [noreboot]
  truncate -s 40G "$DISK" 2>/dev/null || true
  # Blank 1.44M floppy image: the default empty QEMU floppy makes
  # grub-probe spin on fd0 I/O errors during the bootloader step
  # (ubiquity crashes/hangs at "Configuring boot loader").
  truncate -s 1440K "$TEST_DIR/floppy.img" 2>/dev/null || true
  : > "$SERIAL"
  local seed_drive=() noreboot=()
  [[ -n "${2:-}" ]] && seed_drive=(-drive "file=$2,format=raw,if=ide,index=3,readonly=on,media=cdrom")
  [[ "${3:-}" == noreboot ]] && noreboot=(-no-reboot)
  qemu-system-x86_64 -enable-kvm -machine accel=kvm -cpu host -boot order=dc \
    -m "${VM_RAM_MB:-8192}" -smp "${VM_CPUS:-4}" "${noreboot[@]}" \
    -drive "file=$ISO_ACTUAL,format=raw,if=ide,index=2,readonly=on,media=cdrom" "${seed_drive[@]}" \
    -drive "file=$TEST_DIR/floppy.img,format=raw,if=floppy,index=0" \
    -drive "file=$DISK,format=raw,if=ide,index=0" \
    -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=net0 \
    -display none -serial "file:$SERIAL" &
  qemu_pid=$!
  sleep 2; kill -0 "$qemu_pid" 2>/dev/null || { echo "QEMU died at startup; see $SERIAL" >&2; tail -20 "$SERIAL"; exit 1; }
}

# Phase 2: boot the installed system from disk alone. SeaBIOS with the
# ISO attached prefers the CD over the disk's GRUB even with
# `-boot order=dc`, so the installed boot must not have CDs attached.
start_qemu_installed() {
  : > "$SERIAL.installed"
  qemu-system-x86_64 -enable-kvm -machine accel=kvm -cpu host -boot c \
    -m "${VM_RAM_MB:-8192}" -smp "${VM_CPUS:-4}" \
    -drive "file=$TEST_DIR/floppy.img,format=raw,if=floppy,index=0" \
    -drive "file=$DISK,format=raw,if=ide,index=0" \
    -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=net0 \
    -display none -serial "file:$SERIAL.installed" &
  qemu_pid=$!
  sleep 2; kill -0 "$qemu_pid" 2>/dev/null || { echo "QEMU died at installed-boot startup; see $SERIAL.installed" >&2; exit 1; }
}

# ---------------------------------------------------------------- live mode
if [[ "$MODE" == live ]]; then
  ISO_ACTUAL="$ISO"; start_qemu "$ISO"
  echo "Live-booting $ISO for ${VM_LIVE_SECONDS:-180}s (serial: $SERIAL) ..."
  sleep "${VM_LIVE_SECONDS:-180}"
  if grep -qiE 'kernel panic|end kernel panic' "$SERIAL"; then echo "FAIL: kernel panic in live boot"; exit 1; fi
  if [[ -s "$SERIAL" ]]; then echo "BOOT-OK (no panic; install-mode test recommended)"; exit 0; fi
  echo "FAIL: no serial output — machine may need graphical console check"; exit 1
fi

# --------------------------------------------------------------- install mode
echo "== VM install test: $PRETTY (Ubuntu $VERSION)"
WORK_ISO="$TEST_DIR/test-$VERSION.iso"; MAPS=(); SEED_ISO=""
mkdir -p "$TEST_DIR/cfg"
for pair in "boot/grub/grub.cfg:grub.cfg" "isolinux/txt.cfg:txt.cfg"; do
  src="${pair%%:*}"; dst="$TEST_DIR/cfg/${pair##*:}"
  xorriso -osirrox on -indev "$ISO" -extract "/$src" "$dst" >/dev/null 2>&1 || continue
  [[ -s "$dst" ]] && MAPS+=( -map "$dst" "/$src" )
done

BEFORE=""
if [[ "$MAJOR" -ge 24 ]]; then
  SEED_DIR="$TEST_DIR/seed"; mkdir -p "$SEED_DIR"
  HASH="$(openssl passwd -6 ubuntu)"
  {
    echo "#cloud-config"
    cat <<YAML
autoinstall:
  version: 1
  locale: en_US.UTF-8
  keyboard: {layout: us}
  identity: {hostname: hephabuntu-$MAJOR, username: ubuntu, password: "$HASH"}
  ssh: {install-server: true, allow-pw: true}
  packages: [openssh-server]
  storage: {layout: {name: direct}}
  runcmd:
    - [systemctl, enable, ssh]
YAML
  } > "$SEED_DIR/user-data"
  printf 'instance-id: hephabuntu-%s\nlocal-hostname: hephabuntu-%s\n' "$MAJOR" "$MAJOR" > "$SEED_DIR/meta-data"
  SEED_ISO="$TEST_DIR/cidata.iso"
  genisoimage -quiet -output "$SEED_ISO" -volid CIDATA -joliet -rock "$SEED_DIR/user-data" "$SEED_DIR/meta-data"
  # Belt and braces: Subiquity also reads /autoinstall.yaml directly from
  # the installation medium, independent of cloud-init/CIDATA discovery.
  tail -n +2 "$SEED_DIR/user-data" > "$TEST_DIR/autoinstall.yaml"
  MAPS+=( -map "$TEST_DIR/autoinstall.yaml" /autoinstall.yaml )
  BEFORE="autoinstall"
  PARAMS="ds=nocloud console=ttyS0,115200"
elif [[ "$MAJOR" -ge 20 ]]; then
  cat > "$TEST_DIR/hephabuntu.seed" <<'EOF'
d-i debian-installer/locale string en_US.UTF-8
d-i console-setup/ask_detect boolean false
d-i console-setup/layoutcode string us
d-i keyboard-configuration/layoutcode string us
d-i keyboard-configuration/xkb-keymap select us
d-i clock-setup/utc boolean true
d-i partman-auto/method string regular
d-i partman-auto/filesystem string ext4
d-i partman-auto/choose_partition select finish
d-i partman/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman-lvm/confirm boolean true
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true
d-i passwd/user-fullname string Hephabuntu User
d-i passwd/username string ubuntu
d-i passwd/user-password string ubuntu
d-i passwd/user-password-again string ubuntu
d-i user-setup/allow-password-weak boolean true
d-i mirror/http/hostname string archive.ubuntu.com
d-i mirror/http/directory string /ubuntu
d-i clock-setup/zone string UTC
ubiquity download_updates boolean false
ubiquity/install_bootloader boolean false
d-i pkgsel/include string openssh-server
d-i pkgsel/upgrade select none
d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean true
d-i grub-installer/bootdev string /dev/sda
# Ubiquity's grub-installer script dies under set -e in this VM and the
# noninteractive frontend then crashes on its retry prompt; Ubiquity has
# no preseed/late_command support. Workaround: a partman/early_command
# kernel-cmdline token (casper-preseed writes it straight into the live
# debconf DB, bypassing seed-file parsing) copies our hook script from
# the CD into the live rootfs's target-config dir at partman start;
# Ubiquity runs it before its bootloader stage, where it re-sets
# install_bootloader=false at runtime and installs GRUB manually.
d-i preseed/late_command string cp /cdrom/hephabuntu-smoke.sh /target/usr/local/bin/hephabuntu-smoke.sh; chmod +x /target/usr/local/bin/hephabuntu-smoke.sh
EOF
  cp "$SCRIPT_DIR/smoke-test.sh" "$TEST_DIR/hephabuntu-smoke.sh"
  cat > "$TEST_DIR/hephabuntu-hook.sh" <<'HOOKEOF'
#!/bin/sh
exec >>/target/tmp/hephabuntu-hook.log 2>&1
echo "hook-start $(date)"
cp /cdrom/hephabuntu-smoke.sh /target/usr/local/bin/hephabuntu-smoke.sh 2>/dev/null; chmod +x /target/usr/local/bin/hephabuntu-smoke.sh 2>/dev/null; echo smoke-cp-ok
# The stock grub-installer script dies under set -e in this VM (and the
# noninteractive frontend then crashes on its retry prompt). Replace it
# in the live rootfs with a wrapper that just installs GRUB manually
# and exits 0; Ubiquity's GrubInstaller component runs only this file.
cat > /usr/share/grub-installer/grub-installer <<'WRAPEOF'
#!/bin/sh
echo "wrapper: args=$*" >>/target/tmp/hephabuntu-hook.log 2>&1
root="${1:-/target}"
mount --bind /dev "$root/dev" 2>/dev/null
mount --bind /proc "$root/proc" 2>/dev/null
mount --bind /sys "$root/sys" 2>/dev/null
chroot "$root" grub-install /dev/sda >>/target/tmp/hephabuntu-hook.log 2>&1
rc1=$?
chroot "$root" update-grub >>/target/tmp/hephabuntu-hook.log 2>&1
rc2=$?
echo "wrapper grub-install-rc=$rc1 update-grub-rc=$rc2" >>/target/tmp/hephabuntu-hook.log
[ "$rc1" = 0 ] && [ "$rc2" = 0 ]
WRAPEOF
chmod +x /usr/share/grub-installer/grub-installer; echo wrapper-installed
mount --bind /dev /target/dev 2>/dev/null; mount --bind /proc /target/proc 2>/dev/null; mount --bind /sys /target/sys 2>/dev/null; echo binds-ok
chroot /target grub-install /dev/sda; echo grub-install-rc=$?
chroot /target update-grub; echo update-grub-rc=$?
echo hook-done
HOOKEOF
  chmod +x "$TEST_DIR/hephabuntu-hook.sh"
  MAPS+=( -map "$TEST_DIR/hephabuntu.seed" /preseed/hephabuntu.seed
          -map "$TEST_DIR/hephabuntu-smoke.sh" /hephabuntu-smoke.sh
          -map "$TEST_DIR/hephabuntu-hook.sh" /hephabuntu-hook.sh )
  # noninteractive token: start-ubiquity-dm execs `ubiquity noninteractive`
  # (debconf frontend — no GUI pages, answers come purely from the preseed).
  # GTK --automatic still parks on the keyboard page, so don't use it here.
  PARAMS="file=/cdrom/preseed/hephabuntu.seed preseed/file=/cdrom/preseed/hephabuntu.seed auto=true priority=critical noninteractive 'partman/early_command=cp\$IFS/cdrom/hephabuntu-hook.sh\$IFS/usr/lib/ubiquity/target-config/99hephabuntu-grub;chmod\$IFS+x\$IFS/usr/lib/ubiquity/target-config/99hephabuntu-grub;echo\$IFSran>/tmp/hephabuntu-partman-early.log' user=ubuntu passwd=ubuntu console=ttyS0,115200"
else
  echo "18.04 uses the same preseed template as 20.04/22.04; continuing." >&2
  cat > "$TEST_DIR/hephabuntu.seed" <<'EOF'
d-i debian-installer/locale string en_US
d-i console-setup/ask_detect boolean false
d-i console-setup/layoutcode string us
d-i keyboard-configuration/layoutcode string us
d-i keyboard-configuration/xkb-keymap select us
d-i clock-setup/utc boolean true
d-i partman-auto/method string regular
d-i partman-auto/filesystem string ext4
d-i partman/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman-lvm/confirm boolean true
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true
d-i passwd/user-fullname string Hephabuntu User
d-i passwd/username string ubuntu
d-i passwd/user-password string ubuntu
d-i passwd/user-password-again string ubuntu
d-i user-setup/allow-password-weak boolean true
d-i mirror/http/hostname string archive.ubuntu.com
d-i mirror/http/directory string /ubuntu
d-i clock-setup/zone string UTC
ubiquity download_updates boolean false
ubiquity/install_bootloader boolean false
d-i pkgsel/include string openssh-server
d-i pkgsel/upgrade select none
d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean true
d-i grub-installer/bootdev string /dev/sda
# Ubiquity's grub-installer script dies under set -e in this VM and the
# noninteractive frontend then crashes on its retry prompt; Ubiquity has
# no preseed/late_command support. Workaround: a partman/early_command
# kernel-cmdline token (casper-preseed writes it straight into the live
# debconf DB, bypassing seed-file parsing) copies our hook script from
# the CD into the live rootfs's target-config dir at partman start;
# Ubiquity runs it before its bootloader stage, where it re-sets
# install_bootloader=false at runtime and installs GRUB manually.
d-i preseed/late_command string cp /cdrom/hephabuntu-smoke.sh /target/usr/local/bin/hephabuntu-smoke.sh; chmod +x /target/usr/local/bin/hephabuntu-smoke.sh
EOF
  cp "$SCRIPT_DIR/smoke-test.sh" "$TEST_DIR/hephabuntu-smoke.sh"
  cat > "$TEST_DIR/hephabuntu-hook.sh" <<'HOOKEOF'
#!/bin/sh
exec >>/target/tmp/hephabuntu-hook.log 2>&1
echo "hook-start $(date)"
cp /cdrom/hephabuntu-smoke.sh /target/usr/local/bin/hephabuntu-smoke.sh 2>/dev/null; chmod +x /target/usr/local/bin/hephabuntu-smoke.sh 2>/dev/null; echo smoke-cp-ok
# The stock grub-installer script dies under set -e in this VM (and the
# noninteractive frontend then crashes on its retry prompt). Replace it
# in the live rootfs with a wrapper that just installs GRUB manually
# and exits 0; Ubiquity's GrubInstaller component runs only this file.
cat > /usr/share/grub-installer/grub-installer <<'WRAPEOF'
#!/bin/sh
echo "wrapper: args=$*" >>/target/tmp/hephabuntu-hook.log 2>&1
root="${1:-/target}"
mount --bind /dev "$root/dev" 2>/dev/null
mount --bind /proc "$root/proc" 2>/dev/null
mount --bind /sys "$root/sys" 2>/dev/null
chroot "$root" grub-install /dev/sda >>/target/tmp/hephabuntu-hook.log 2>&1
rc1=$?
chroot "$root" update-grub >>/target/tmp/hephabuntu-hook.log 2>&1
rc2=$?
echo "wrapper grub-install-rc=$rc1 update-grub-rc=$rc2" >>/target/tmp/hephabuntu-hook.log
[ "$rc1" = 0 ] && [ "$rc2" = 0 ]
WRAPEOF
chmod +x /usr/share/grub-installer/grub-installer; echo wrapper-installed
mount --bind /dev /target/dev 2>/dev/null; mount --bind /proc /target/proc 2>/dev/null; mount --bind /sys /target/sys 2>/dev/null; echo binds-ok
chroot /target grub-install /dev/sda; echo grub-install-rc=$?
chroot /target update-grub; echo update-grub-rc=$?
echo hook-done
HOOKEOF
  chmod +x "$TEST_DIR/hephabuntu-hook.sh"
  MAPS+=( -map "$TEST_DIR/hephabuntu.seed" /preseed/hephabuntu.seed
          -map "$TEST_DIR/hephabuntu-smoke.sh" /hephabuntu-smoke.sh
          -map "$TEST_DIR/hephabuntu-hook.sh" /hephabuntu-hook.sh )
  # noninteractive token — see the 20/22 branch above for why.
  PARAMS="preseed/file=/cdrom/preseed/hephabuntu.seed auto=true priority=critical noninteractive 'partman/early_command=cp\$IFS/cdrom/hephabuntu-hook.sh\$IFS/usr/lib/ubiquity/target-config/99hephabuntu-grub;chmod\$IFS+x\$IFS/usr/lib/ubiquity/target-config/99hephabuntu-grub;echo\$IFSran>/tmp/hephabuntu-partman-early.log' user=ubuntu passwd=ubuntu console=ttyS0,115200"
fi

# Append kernel params to grub (linux lines) and isolinux (append lines).
for cfg in "$TEST_DIR"/cfg/*; do
  [[ -f "$cfg" ]] || continue
  # Point the stock preseed file= token at our seed file too.
  sed -i 's|file=/cdrom/preseed/ubuntu\.seed|file=/cdrom/preseed/hephabuntu.seed|g' "$cfg"
  # maybe-ubiquity (stock default entry) makes start-ubiquity-dm launch
  # the GTK frontend with --greeter (Try/Install page). Drop it (and
  # only-ubiquity) so the noninteractive token from PARAMS is the only
  # ubiquity token start-ubiquity-dm acts on.
  sed -i 's/\bmaybe-ubiquity\b//g; s/\bonly-ubiquity\b//g' "$cfg"
  sed -i "/linux.*vmlinuz/ s|\$| $PARAMS|; /^ *append/ s|\$| $PARAMS|" "$cfg"
  # 'autoinstall' must be a kernel parameter (before ---), otherwise the
  # installer stops to ask for confirmation / never picks the config up.
  [[ -n "${BEFORE:-}" ]] && sed -i "/linux.*vmlinuz/ s|---|$BEFORE ---|" "$cfg" || true
done
[[ ${#MAPS[@]} -gt 0 ]] || { echo "no boot config found in $ISO" >&2; exit 1; }
rm -f "$WORK_ISO"
xorriso -indev "$ISO" -outdev "$WORK_ISO" -boot_image isolinux keep -- -boot_image any replay -- \
  "${MAPS[@]}" -commit >/dev/null 2>&1 || { echo "failed to build test ISO" >&2; exit 1; }
ISO_ACTUAL="$WORK_ISO"

start_qemu "$WORK_ISO" "$SEED_ISO" noreboot
echo "Waiting up to ${VM_TIMEOUT:-1800}s for install + SSH on 127.0.0.1:2222 ..."
deadline=$(( $(date +%s) + ${VM_TIMEOUT:-1800} ))
phase=install
until ssh_guest true 2>/dev/null; do
  # Preseed (noninteractive) installs don't always make QEMU exit on the
  # guest reboot (-no-reboot): the guest may reboot straight back into
  # the live CD. A second getty banner in the serial log means the
  # installer rebooted — treat that as install-complete.
  n_banner=$(grep -ac 'Ubuntu .* LTS .* ttyS0' "$SERIAL" 2>/dev/null || true)
  n_banner="${n_banner//[!0-9]/}"
  if [[ "$phase" == install ]] && { [[ "${n_banner:-0}" -ge 2 ]] || grep -aq 'Installation complete\.' "$SERIAL" 2>/dev/null; }; then
    echo "Installer rebooted into the live CD again; booting installed system from disk"
    kill "$qemu_pid" 2>/dev/null; wait "$qemu_pid" 2>/dev/null; qemu_pid=""
    phase=installed
    start_qemu_installed
    continue
  fi
  if ! kill -0 "$qemu_pid" 2>/dev/null; then
    wait "$qemu_pid" 2>/dev/null; qemu_pid=""
    if [[ "$phase" == install ]]; then
      echo "Installer finished and rebooted (QEMU exited); booting installed system from disk"
      phase=installed
      start_qemu_installed
      continue
    fi
    echo "FAIL: QEMU exited during installed boot; serial tail:"; tail -30 "$SERIAL.installed"; exit 1
  fi
  if [[ $(date +%s) -ge $deadline ]]; then
    echo "FAIL: SSH never came up (phase=$phase); serial tail:"
    tail -30 "$SERIAL"; [[ "$phase" == installed ]] && tail -30 "$SERIAL.installed"
    exit 1
  fi
  sleep 10
done
echo "SSH up — giving cloud-init/services a moment, then smoke test"
sleep 20
"${SSHPASS[@]}" ssh "${SSH_OPTS[@]}" ubuntu@127.0.0.1 \
  "EXPECTED_PRETTY='$PRETTY' bash -s" < "$SCRIPT_DIR/smoke-test.sh" 2>&1 | tee "$SMOKE_LOG"
rc=${PIPESTATUS[0]:-1}
[[ "$rc" == 0 ]] && echo "VM-TEST PASS $VERSION (disk kept: $DISK)" || echo "VM-TEST FAIL $VERSION rc=$rc (log: $SMOKE_LOG, disk: $DISK)"
exit "$rc"
