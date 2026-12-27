# Building Hephabuntu

Hephabuntu is built from the official Ubuntu Desktop amd64 ISO for each
supported revision. The pretty name is **Hephabuntu XX**, where XX is the
Ubuntu major version:

| Hephabuntu | Ubuntu base | Stock ISO (pinned point release) |
| :--- | :--- | :--- |
| Hephabuntu 18 | Ubuntu 18.04 LTS | `ubuntu-18.04.6-desktop-amd64.iso` |
| Hephabuntu 20 | Ubuntu 20.04 LTS | `ubuntu-20.04.6-desktop-amd64.iso` |
| Hephabuntu 22 | Ubuntu 22.04 LTS | `ubuntu-22.04.5-desktop-amd64.iso` |
| Hephabuntu 24 | Ubuntu 24.04 LTS | `ubuntu-24.04.5.1-desktop-amd64.iso` |
| Hephabuntu 26 | Ubuntu 26.04 LTS | `ubuntu-26.04.1-desktop-amd64.iso` |

The one customization script, [`customize.sh`](customize.sh), is the single
source of truth. It runs inside the extracted ISO rootfs during an ISO build
**and** standalone on an already-installed Ubuntu system, so the scripted
path and the manual path in [`docs/MANUAL-BUILD.md`](docs/MANUAL-BUILD.md)
always produce the same system.

## Quick start (scripted)

```bash
cd Build
./download-isos.sh        # official ISOs + SHA256 verify (work dir is outside the repo)
./build-iso.sh 24.04      # one revision, e.g. Hephabuntu 24
./build-all.sh            # all five revisions, sequentially, failures isolated
./vm-test/vm-test.sh 24.04  # unattended install in QEMU/KVM + smoke test
./release-split.sh Hephabuntu-build-work/output/hephabuntu-24.04-desktop-amd64.iso
```

Host requirements: `xorriso`, `squashfs-tools` (`unsquashfs`/`mksquashfs`),
`aria2` (optional but recommended — multi-connection ISO downloads are
several times faster on links that shape single connections),
`qemu-system-x86_64` (+ `/dev/kvm` for speed), and one root method —
`sudo` (normal workstations), a Docker daemon (`--method docker`), or user
namespaces (`--method unshare`). See the wiki page *Building the ISO*.

## Layout

| Path | What it is |
| :--- | :--- |
| `download-isos.sh` | Fetch + SHA256-verify the five stock ISOs |
| `config/versions.conf` | Pinned ISO file / mirror / builder image per revision |
| `customize.sh` | Branding `Hephabuntu XX`, snap removal, GRUB timeout, packages, Docker stack, emulators, AI-tool hooks. Logs every app to `/opt/hephabuntu/compatibility.tsv` |
| `build-iso.sh` | Extract → chroot-customize → re-squash → xorriso repack (boot entries preserved) |
| `build-all.sh` | All revisions sequentially + `BUILD-SUMMARY.txt` |
| `vm-test/vm-test.sh` | QEMU/KVM unattended install (autoinstall ≥24.04, preseed ≤22.04) + SSH smoke test |
| `vm-test/smoke-test.sh` | In-guest checks: pretty name, no snapd, key packages, services |
| `release-split.sh` | Split a >2 GiB ISO into 1800 MiB GitHub Release parts + checksums |
| `../download.sh` (repo root) | User-facing downloader: fetch a Release's parts, verify SHA256, assemble the single ISO (`curl … \| bash -s -- 26`) |
| `docs/MANUAL-BUILD.md` | Every step by hand, no build script required (Cubic variant included) |
| `docs/COMPATIBILITY.md` | Per-version app availability expectations |
| `wiki/` | Source of the GitHub Wiki pages (pushed to the `.wiki.git` repo) |

## Publishing the wiki

GitHub wikis are a separate git repository (`<repo>.wiki.git`); the pages
in `wiki/` here are its source. After `gh auth login` works:

```bash
git clone https://github.com/bAN0NYM0US/Hephabuntu.wiki.git /tmp/hephabuntu-wiki
cp Build/wiki/*.md /tmp/hephabuntu-wiki/
cd /tmp/hephabuntu-wiki && git add -A && git commit -m "Hephabuntu wiki" && git push
```

(One-time setup on a fresh repo: enable the wiki feature, then create
the first page once through the web UI — GitHub only provisions the
`.wiki.git` repository at that point; a bare first push is refused with
"Repository not found". After that, clone/push works as above.)

Build artifacts (stock ISOs, extracted trees, output ISOs, VM disks) live in
`Hephabuntu-build-work/` inside the repo by default — override with
`HEPHABUNTU_WORK` —
and are covered by `.gitignore`. They are never committed; finished ISOs are
distributed as split parts attached to a GitHub Release (releases have no
total-size limit on free accounts, but each file must be < 2 GiB).

## Post-install mode

On a stock Ubuntu install, the same customization runs standalone:

```bash
cd Build
sudo UBUNTU_VERSION="$(lsb_release -rs)" ./customize.sh
```

Reboot afterwards. Optional extras are env-gated: `INSTALL_AI_TOOLS=1`,
`INSTALL_DOCKER_DESKTOP=1`, and `STRATA_INSTALL_CMD` / `HERMES_INSTALL_CMD` /
`OPENCODE_INSTALL_CMD` for apps whose upstream installs are not pinned in the
main README (see `docs/COMPATIBILITY.md`).
