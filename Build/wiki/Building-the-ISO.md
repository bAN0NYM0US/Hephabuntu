# Building the ISO

Everything is in the repo's `Build/` directory and is open source
(Unlicense, same as the rest of Hephabuntu).

## Host requirements

- Ubuntu/Debian host, ~50–100 GB free disk per revision built
  (stock ISO + extracted tree + output ISO; work dir is outside the repo)
- `xorriso`, `squashfs-tools`, `curl` — `sudo apt install xorriso squashfs-tools`
- For VM testing: `qemu-system-x86_64` and `/dev/kvm` (`qemu-utils` optional)
- One root method for the chroot step: `sudo` (normal), a Docker daemon
  (`--method docker`), or user namespaces (`--method unshare`)

## Scripted build

```bash
git clone https://github.com/bAN0NYM0US/Hephabuntu.git
cd Hephabuntu/Build

./download-isos.sh                 # 5 stock ISOs, SHA256-verified, resumable
./build-iso.sh 24.04               # Hephabuntu 24 (one revision)
./build-all.sh                     # 18.04, 20.04, 22.04, 24.04, 26.04 in order
./vm-test/vm-test.sh 24.04         # unattended install + smoke test in QEMU/KVM
./release-split.sh ../Hephabuntu-build-work/output/hephabuntu-24.04-desktop-amd64.iso
```

Artifacts land in `../Hephabuntu-build-work/` (`isos/`, `output/`,
`vm-test-*/`; override with `HEPHABUNTU_WORK`). Nothing large is ever
committed to git.

## How it works

1. `config/versions.conf` pins the exact stock ISO per revision
   (18.04.6, 20.04.6, 22.04.5, 24.04.5.1, 26.04.1) and its mirror.
2. `build-iso.sh` extracts the ISO (`xorriso`) and unpacks the casper
   image (`unsquashfs`): a single `filesystem.squashfs` on legacy ISOs
   (≤22.04), or the merged `minimal` + `minimal.standard` layers on
   24.04+ (the installed system; the `.live` layer is not merged). It then
   chroot-runs `customize.sh` — branding the pretty name to
   `Hephabuntu XX`, removing `snapd`/`snap-store`, `GRUB_TIMEOUT=0`,
   installing the manifest apps.
3. The rootfs is re-squashed (`mksquashfs -comp xz`) and written back with
   `xorriso -boot_image ... replay`, which preserves the stock
   BIOS/UEFI boot entries. Legacy ISOs replace `filesystem.squashfs`;
   layered ISOs use Cubic's scheme — the customized root becomes the new
   `minimal.squashfs`, `minimal.standard.squashfs` becomes a symlink to
   it, and the live layer is rebuilt with snapd's files snapshotted into
   it (the live installer is a snap and needs snapd; the installed
   system itself stays snap-free). The dpkg manifest, its
   size, and boot-menu labels are regenerated either way.
4. `customize.sh` logs every app as `INSTALLED`/`SKIPPED`/`FAILED` to
   `/opt/hephabuntu/compatibility.tsv` in the image — best-effort per
   version, never a wholesale failure for one missing optional package.

Options: `STRICT=1` fail-fast · `INSTALL_AI_TOOLS=1` clone
ComfyUI/AUTOMATIC1111 · `INSTALL_DOCKER_DESKTOP=1` Docker Desktop .deb
instead of Engine+Compose · `STRATA_INSTALL_CMD` / `HERMES_INSTALL_CMD` /
`OPENCODE_INSTALL_CMD` for apps with no install pinned in the README.

Prefer doing it yourself? [[Manual-Setup]] is the identical process step by
step, including a Cubic GUI path.
