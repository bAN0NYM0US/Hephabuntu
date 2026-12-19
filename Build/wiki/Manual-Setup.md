# Manual setup (no build script)

The full scriptless procedure — download/verify the stock ISO, extract,
chroot-customize by hand (branding, snap removal, package lists), repack
with `mksquashfs` + `xorriso`, VM-test, and split for release — lives in
[`Build/docs/MANUAL-BUILD.md`](https://github.com/bAN0NYM0US/Hephabuntu/blob/main/Build/docs/MANUAL-BUILD.md)
in the repo, mirrored here in outline:

1. **Download** the pinned stock Desktop ISO for your revision and verify
   it against the mirror's `SHA256SUMS` (`versions.conf` lists files/mirrors).
2. **Extract** with `xorriso -osirrox on -indev <iso> -extract / iso`, then
   `sudo unsquashfs -f -d rootfs iso/casper/filesystem.squashfs`.
3. **Chroot** (`mount -t proc`, `--bind /sys`, `--bind /dev`, copy
   `resolv.conf`) and customize: `PRETTY_NAME="Hephabuntu XX"` in
   `/etc/os-release`, `GRUB_TIMEOUT=0`, purge/pin-out `snapd`, enable
   universe/multiverse (+ Mozilla PPA ≥22.04 for apt Firefox), then install
   curl, openssh-server, zsh, fastfetch, gnome-tweaks, Firefox, oh-my-zsh +
   powerlevel10k into `/etc/skel`, Docker Engine, Steam, and the emulators
   available for your release — package-by-package, noting misses.
4. **Repack**: regenerate `filesystem.manifest`/`filesystem.size`,
   `mksquashfs -comp xz`, and `xorriso -indev <stock> -outdev <custom>
   -boot_image isolinux system keep -boot_image any replay -map ... -commit`.
5. **Test** in QEMU (`-cdrom <iso>`, 40 GB disk, user networking with SSH
   forwarded to 2222), install, and run the checks in
   `Build/vm-test/smoke-test.sh`.
6. **Release**: `split -b 1800M` the ISO and publish the parts + SHA256SUMS
   to a GitHub Release (see [[Testing-and-Releases]]).

**Cubic GUI variant:** create a Cubic project from the stock ISO, run
step 3's commands in Cubic's terminal (it handles the chroot), then
Generate. Steps 1, 5 and 6 are unchanged.

For the media/AI first-run setup (Compose stack, VPN env, GPU tools),
see [[Installation]] and the comments at the top of `Build/customize.sh`.
Per-version expectations and known skips: [[Compatibility-Matrix]].
