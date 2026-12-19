# Installation

## From a released ISO (split parts)

GitHub Releases cap each file at < 2 GiB but have no total-size limit, and
even stock Ubuntu 24.04/26.04 ISOs are ~6.3–6.5 GB — so each Hephabuntu ISO
ships as 1800 MiB parts. Download all `.partXX` files for your revision
plus `SHA256SUMS.txt` into one directory, then:

```bash
cat hephabuntu-24.04-desktop-amd64.iso.part* > hephabuntu-24.04-desktop-amd64.iso
sha256sum -c SHA256SUMS.txt
```

Flash it like any Ubuntu ISO (Rufus on Windows, balenaEtcher on
macOS/Linux), boot the USB, and install. The installer recommends
**ZFS without encryption** for a headless/homelab box (choose LUKS only if
you have physical/KVM console access to type the passphrase at reboot).

Ubuntu Pro (optional, extends support): create an Ubuntu One account, get
the free personal-use token, then `sudo pro attach <token>`.

## Convert a stock Ubuntu install (no ISO)

```bash
git clone https://github.com/bAN0NYM0US/Hephabuntu.git
cd Hephabuntu/Build
sudo UBUNTU_VERSION="$(lsb_release -rs)" ./customize.sh
sudo reboot
```

This is the identical customization the ISOs are built with — branding to
`Hephabuntu XX`, snapd removal, GRUB timeout, packages, Docker stack
definition. See [[Compatibility-Matrix]] for what lands on your release,
and your machine's record at `/opt/hephabuntu/compatibility.tsv`.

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
