# Manual build — no build script required

This is every step `download-isos.sh` + `build-iso.sh` + `customize.sh`
perform, written out by hand. Commands assume Ubuntu/Debian host, bash, and
the version `<VER>` (e.g. `24.04`) with pretty name `Hephabuntu <MAJOR>`
(e.g. `Hephabuntu 24`). Run block-by-block; `sudo` prompts are expected.

Host tools:

```bash
sudo apt update && sudo apt install -y xorriso squashfs-tools qemu-system-x86 curl ca-certificates
```

## 1. Download and verify the stock ISO

From the table in [`../README.md`](../README.md) (pinned point releases).
Example for 24.04 — substitute the file/mirror from `config/versions.conf`:

```bash
mkdir -p ~/hephabuntu-work/isos && cd ~/hephabuntu-work/isos
curl -L -o ubuntu-24.04.5.1-desktop-amd64.iso \
  https://releases.ubuntu.com/24.04/ubuntu-24.04.5.1-desktop-amd64.iso
curl -sL https://releases.ubuntu.com/24.04/SHA256SUMS | grep 'ubuntu-24.04.5.1-desktop-amd64.iso' > SHA256SUMS-24.04
sha256sum -c SHA256SUMS-24.04
```

(EOL releases move to `old-releases.ubuntu.com/releases/<VER>/` eventually.)

## 2. Extract the ISO and unpack the live rootfs

```bash
cd ~/hephabuntu-work
mkdir -p extract/rootfs && cd extract
xorriso -osirrox on -indev ../isos/ubuntu-24.04.5.1-desktop-amd64.iso -extract / iso
sudo unsquashfs -f -d rootfs iso/casper/filesystem.squashfs
```

## 3. Enter the rootfs and customize (the manual equivalent of customize.sh)

```bash
sudo mount -t proc proc rootfs/proc
sudo mount --bind /sys rootfs/sys
sudo mount --bind /dev rootfs/dev
sudo cp /etc/resolv.conf rootfs/etc/resolv.conf
sudo chroot rootfs
```

Inside the chroot (`<MAJOR>` = 24 in this example):

```bash
export DEBIAN_FRONTEND=noninteractive
# Branding -> Hephabuntu 24
sed -i -E 's/^PRETTY_NAME=.*/PRETTY_NAME="Hephabuntu 24"/; s/^NAME=.*/NAME="Hephabuntu"/' /etc/os-release
echo 'HEPHABUNTU=24.04' >> /etc/os-release
# Faster headless reboots
sed -i -E 's/^#?GRUB_TIMEOUT=.*/GRUB_TIMEOUT=0/' /etc/default/grub
# Remove snaps (pin first so nothing pulls snapd back in)
printf 'Package: snapd\nPin: release a=*\nPin-Priority: -10\n' | sudo tee /etc/apt/preferences.d/no-snap.pref
printf 'Package: firefox\nPin: origin ""\nPin-Priority: 1001\n' | sudo tee /etc/apt/preferences.d/mozilla-firefox.pref
apt-get update && apt-get purge -y snapd snap-store firefox || true
rm -rf /snap /var/lib/snapd /var/cache/snapd
apt-mark hold snapd
# Repositories + native apt Firefox
apt-get install -y software-properties-common gnupg ca-certificates curl git
add-apt-repository -y universe multiverse restricted
add-apt-repository -y ppa:mozillateam/ppa   # Ubuntu >= 22.04 only
apt-get update
# Base and desktop packages (repeat per package; note any that fail)
for p in curl openssh-server zsh fastfetch gnome-tweaks firefox; do
  apt-get install -y "$p" || echo "MISS $p"
done
systemctl enable ssh || systemctl enable openssh-server || true
# oh-my-zsh + powerlevel10k for new users
git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git /etc/skel/.oh-my-zsh
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
  /etc/skel/.oh-my-zsh/custom/themes/powerlevel10k
cp /etc/skel/.oh-my-zsh/templates/zshrc.zsh-template /etc/skel/.zshrc
sed -i 's/^ZSH_THEME=".*"/ZSH_THEME="powerlevel10k\/powerlevel10k"/' /etc/skel/.zshrc
```

Docker, Steam, the media-stack Compose file, emulators and AI tools are
installed the same way `customize.sh` does them — read its commented
sections (§ Docker, § Steam, § Emulation, § AI) and run the identical
commands, skipping/logging any package your release lacks. The Compose
stack definition it writes is reproduced in the wiki *Media stack* page;
`docker compose up -d` in `/opt/hephabuntu/stack` pulls Plex, the *arr
apps, qBittorrent+Gluetun, Open WebUI and SearXNG on first run.

Leave the chroot and unmount:

```bash
exit
sudo umount rootfs/dev rootfs/sys rootfs/proc
```

## 4. Repack the squashfs and the ISO

```bash
cd ~/hephabuntu-work/extract
sudo chroot rootfs dpkg-query -W -f='${binary:Package} ${Version}\n' > filesystem.manifest
du -sb rootfs > filesystem.size
sudo mksquashfs rootfs new-squashfs.img -noappend -comp xz -b 1048576 -no-progress
# Optional: rename boot-menu labels Ubuntu -> Hephabuntu 24 in
# iso/boot/grub/grub.cfg and/or iso/isolinux/txt.cfg with sed.
xorriso -indev ../isos/ubuntu-24.04.5.1-desktop-amd64.iso \
  -outdev ../hephabuntu-24.04-desktop-amd64.iso \
  -boot_image isolinux keep -- -boot_image any replay -- \
  -map new-squashfs.img /casper/filesystem.squashfs \
  -map filesystem.manifest /casper/filesystem.manifest \
  -map filesystem.size /casper/filesystem.size \
  -map iso/boot/grub/grub.cfg /boot/grub/grub.cfg \
  -commit
sha256sum ../hephabuntu-24.04-desktop-amd64.iso
```

**Ubuntu 24.04+ layered images:** stock ISOs from 24.04 carry
`casper/minimal.squashfs` + `minimal.standard.squashfs` +
`minimal.standard.live.squashfs` instead of one `filesystem.squashfs`.
Manual equivalent of `build-iso.sh`: unsquash `minimal` then
`minimal.standard` merged into `rootfs` (the installed system — do not
merge the `.live` layer), customize that, re-squash it as the new
`minimal.squashfs`, delete the minimal/standard/language layer files,
replace `minimal.standard.squashfs` with a symlink to `minimal.squashfs`
and keep `minimal.standard.live.squashfs` + `install-sources.yaml`
untouched (this is the scheme Cubic uses). Step 2 above therefore reads
`unsquashfs minimal.squashfs` then `unsquashfs minimal.standard.squashfs`
into the same `rootfs`, step 4's `-map` targets
`/casper/minimal.squashfs`, with `-rm` for each dropped layer file and
`-lns minimal.squashfs /casper/minimal.standard.squashfs`. One extra
step for layered images: the live installer is a snap, so before purging
snapd from the installed root, copy snapd's package files (from
`/var/lib/dpkg/info/snapd.list`), its systemd wants symlinks, and the
seeded snap blobs from `/var/lib/snapd/snaps` + `seed/snaps` into the
extracted live-layer rootfs (keeping the live layer's own
`seed/seed.yaml`), and re-squash that as the replacement
`minimal.standard.live.squashfs` — snapd then exists only in the live
session, never in the installed system. Finally replace
`casper/install-sources.yaml` with a single-source config based on the
minimal source (default, path `minimal.squashfs`, size = your
`filesystem.size`): keeping the stock file makes the installer pick the
enhanced-secureboot variation, whose fsimage layered remasters do not
ship (this is what Cubic does).

This preserves the stock bootloader/UEFI entries and replaces only the
live-filesystem payload — the result boots and installs like the stock ISO.

## 5. Test in a VM (manual version)

```bash
truncate -s 40G ~/hephabuntu-work/test.img
qemu-system-x86_64 -enable-kvm -m 8192 -smp 4 \
  -cdrom ~/hephabuntu-work/hephabuntu-24.04-desktop-amd64.iso \
  -drive file=~/hephabuntu-work/test.img,format=raw,if=ide,index=0 \
  -netdev user,id=n0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=n0
```

Install interactively, reboot, then verify: `grep PRETTY_NAME /etc/os-release`
shows `Hephabuntu 24`, `dpkg -l snapd` finds nothing, and your added apps
launch. (The scripted `vm-test/vm-test.sh` automates this with an
unattended autoinstall/preseed and `smoke-test.sh`.)

## 6. Split for a GitHub Release

Releases have no total-size limit but each file must be < 2 GiB:

```bash
mkdir release && split -b 1800M -d -a 2 hephabuntu-24.04-desktop-amd64.iso \
  release/hephabuntu-24.04-desktop-amd64.iso.part
cd release && sha256sum hephabuntu-24.04-desktop-amd64.iso.part* > SHA256SUMS-parts.txt
sha256sum ../hephabuntu-24.04-desktop-amd64.iso > SHA256SUMS.txt
```

## Cubic (GUI) variant

Install [Cubic](https://github.com/PJ-Singh-001/Cubic), create a new
project from the same stock ISO, and inside Cubic's terminal tab run
exactly step 3 above (Cubic chroots for you), then **Generate** the ISO.
Everything before/after (download+verify, VM test, splitting) is identical.
