# Hephabuntu 18 (release 18.0)

Based on **Ubuntu 18.04.6 LTS** (Desktop, amd64). The OS reports itself
only as `Hephabuntu 18`; "18.0" names this version's files inside the
unified Hephabuntu v1.0 Release and its ISO filename.

**Status:** first in the release sequence — build, VM test, upload, and
download-script verification in progress. This page is finalized with the
actual build results before the 18.0 files are published in Hephabuntu v1.0.

## Download

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 18
```

One command → one verified `hephabuntu-18.0-desktop-amd64.iso`. See
[[Installation]].

## Branding and identity

- `/etc/os-release`: `PRETTY_NAME="Hephabuntu 18"`, `NAME="Hephabuntu"`
  (plus a `HEPHABUNTU=18.04` marker). Boot-menu entry titles say
  Hephabuntu 18; installer file paths are never rewritten.
- Ships the repo artwork at `/usr/share/backgrounds/hephabuntu/`
  (`hu_wallpaper.png`, `hu_logo.png`). The repo wallpaper **is** the
  default desktop wallpaper (system dconf default) — every stock Ubuntu
  wallpaper is removed.
- **Terminal:** the Hephabuntu ASCII art ships at
  `/usr/share/hephabuntu/fastfetch_ascii.txt`, and new accounts get a
  default fastfetch config (`/etc/skel/.config/fastfetch/config.jsonc`)
  whose logo source is that file with `type: file-raw` — it renders in
  *any* terminal (the full-colour `fastfetch_full.png` needs an
  image-capable terminal; ASCII always works). Whether the fastfetch
  binary itself landed on 18.04 is recorded in the compatibility sheet —
  apt has no fastfetch for bionic and the upstream .deb needs a newer
  glibc, so this is best-effort and logged either way.
- `GRUB_TIMEOUT=0` — headless/remote reboots don't wait at a menu.

## Removed

- **Snap, completely:** snapd purged and pinned out, Snap Store and
  snap-seeded apps gone, no snap updates to worry about. (18.04's
  Firefox is a regular .deb, so nothing replaces it.)
- Stock Ubuntu naming in os-release and boot titles.

## Added / tweaked (best-effort per release)

Installed by the build when the 18.04 archives provide them (the exact
landed set is recorded in `hephabuntu-18.0-compatibility.tsv` on the
Release and at `/opt/hephabuntu/compatibility.tsv` on the system):

- Base CLI: `curl`, `openssh-server` (enabled at boot), `zsh` with
  oh-my-zsh + powerlevel10k pre-seeded for new accounts, JetBrains Mono
  Nerd Font.
- `gnome-tweaks`.
- Firefox (apt .deb from the Ubuntu archive).
- Docker Engine + `/opt/hephabuntu/stack/compose.yaml` (Plex,
  Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, Open WebUI, SearXNG —
  images pull on first `docker compose up -d`).
- Steam (multiverse) when available for bionic.
- RetroArch with PS1/PS2/PSP libretro cores, preconfigured (best-effort
  per release; exact set in the compatibility sheet).

## Skipped — logged, with the opt-in where one exists

- GNOME Shell extensions (Burn-My-Windows, Wobbly Windows): no apt
  packages for 18.04's GNOME 3.28 — install manually per [[Manual-Setup]].
- Standalone emulators and ES-DE are intentionally not included —
  RetroArch (above) is the only emulator stack.
- Xenia (Xbox 360): the manifest's build is Windows-only; not attempted.
- OpenCode / Hermes Agent / Strata: install commands aren't pinned
  upstream; set `OPENCODE_INSTALL_CMD` / `HERMES_INSTALL_CMD` /
  `STRATA_INSTALL_CMD` at build time, or install after first boot.
- ComfyUI / AUTOMATIC1111: cloned only with `INSTALL_AI_TOOLS=1`; GPU
  dependencies install on first run.
- Docker Desktop: opt-in (`INSTALL_DOCKER_DESKTOP=1`); default is
  Docker Engine + Compose, which also works headless/in VMs.

## Updates

Official Ubuntu updates are untouched: `archive.ubuntu.com` /
`security.ubuntu.com` sources are never modified (they still serve
bionic), so `apt update` pulls exactly what stock 18.04 would. Universe/
multiverse are enabled. Snap is the only deliberate exception — removed
entirely. Ubuntu Pro (`sudo pro attach <token>`) extends 18.04 security
support and is recommended for this base.
