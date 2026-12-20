# Installation

## The easy way: one command, one ISO

GitHub caps each Release file at < 2 GiB (no total-size limit), and even
stock Ubuntu ISOs are 2.5–6.5 GB — so each Hephabuntu ISO ships on its
GitHub Release as split parts (`hephabuntu-18.0-desktop-amd64.iso.part00`,
`.part01`, …). **You never download or join those parts by hand.** The
repo-root `download.sh` does everything: finds the right Release, downloads
all parts (resumable), verifies every part **and** the assembled ISO
against the published SHA256 checksums, and leaves you with a single
installable ISO:

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
```

Replace `18` with `20`, `22`, `24` or `26` for the other versions. You end
up with one file in the current directory, e.g.
`hephabuntu-18.0-desktop-amd64.iso`, SHA256-verified, ready to flash. The
part files are deleted afterwards (pass `--keep-parts` to keep them).
Re-running the command resumes partial downloads and skips a verified ISO.

| Option | Effect |
| :--- | :--- |
| `18` / `20` / `22` / `24` / `26` | Version to download (also accepts `18.0`, `18.04`, …) |
| _(none)_ | Uses the latest Release when it holds exactly one ISO |
| `--tag 18.0` | Specific Release tag (default per version: `X.0`) |
| `-o ~/path/file.iso` | Output ISO path/name |
| `--keep-parts` | Keep the downloaded `.partXX` files |

From a repo clone instead of the pipe: `./download.sh 18` — identical
result. Requirements: `bash`, `curl`, `python3`, `sha256sum` (aria2 is
used automatically when installed, for faster multi-connection parts).

## Manual way (only if you must)

Download **all** `.partXX` files for your version plus `SHA256SUMS.txt`
from the [Release](https://github.com/bAN0NYM0US/Hephabuntu/releases) into
one directory, then:

```bash
cat hephabuntu-18.0-desktop-amd64.iso.part* > hephabuntu-18.0-desktop-amd64.iso
sha256sum -c SHA256SUMS.txt
```

## Flash and install

Flash the single ISO like any Ubuntu ISO (Rufus on Windows, balenaEtcher
on macOS/Linux), boot the USB, and install. The installer recommends
**ZFS without encryption** for a headless/homelab box (choose LUKS only if
you have physical/KVM console access to type the passphrase at reboot).

Ubuntu Pro (optional, extends support — worthwhile on the EOL 18.04/20.04
bases): create an Ubuntu One account, get the free personal-use token,
then `sudo pro attach <token>`.

## Convert a stock Ubuntu install (no ISO)

```bash
git clone https://github.com/bAN0NYM0US/Hephabuntu.git
cd Hephabuntu/Build
sudo UBUNTU_VERSION="$(lsb_release -rs)" ./customize.sh
sudo reboot
```

This is the identical customization the ISOs are built with — branding to
`Hephabuntu XX`, snapd removal, GRUB timeout, packages, Docker stack
definition. See your version's page ([[Hephabuntu-18]] … [[Hephabuntu-26]])
for exactly what lands, and your machine's record at
`/opt/hephabuntu/compatibility.tsv`.

## Updates keep working

Official Ubuntu updates are untouched: the `archive.ubuntu.com` /
`security.ubuntu.com` sources are never modified, so `apt update` and
Unattended Upgrades pull exactly what stock Ubuntu would. The only
additions are enabled repositories (universe/multiverse) and, on
22.04+, the Mozilla Team PPA that supplies the non-Snap Firefox ESR.
Snap is the one deliberate exception: snapd is fully removed, so nothing
snap-based exists to update.

## First run: the Docker stack

Plex, Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, Open WebUI and SearXNG
are installed as a Compose definition in `/opt/hephabuntu/stack` (images
pull on first start — the ISO stays lean; GPU/AI tools likewise install on
first run, see [[Manual-Setup]]):

```bash
cd /opt/hephabuntu/stack
cp .env.example .env   # set your VPN provider for Gluetun/qBittorrent
docker compose up -d
```

Put media under `/srv/hephabuntu/media` and downloads under
`/srv/hephabuntu/downloads` (created by the build).
