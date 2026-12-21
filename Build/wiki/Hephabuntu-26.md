# Hephabuntu 26 (release 26.0)

Based on **Ubuntu 26.04.1 LTS** (Desktop, amd64). The OS reports itself
only as `Hephabuntu 26`; "26.0" names this version's files inside the
unified Hephabuntu v1.0 Release and its ISO filename.

**Status:** released in Hephabuntu v1.0 (26.0 files). Automated VM
install test: **PASS** (12/12 smoke checks, 2026-12-20), and the
download script verified end-to-end against the published Release.

## Download

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s
```

Pick `26` in the menu (or pass `-- 26`) → one verified
`hephabuntu-26.0-desktop-amd64.iso`. See [[Installation]].

## Branding and identity

- `/etc/os-release`: `PRETTY_NAME="Hephabuntu 26"`, `NAME="Hephabuntu"`
  (plus a `HEPHABUNTU=26.04` marker). Boot-menu entry titles say
  Hephabuntu 26; installer file paths are never rewritten.
- Ships the repo artwork at `/usr/share/backgrounds/hephabuntu/`
  (`hu_wallpaper.png`, `hu_logo.png`). The repo wallpaper **is** the
  default desktop wallpaper (system dconf default) — every stock Ubuntu
  wallpaper is removed.
- **Terminal:** fastfetch is in the Ubuntu archive on 26.04 and installed
  from apt, with the Hephabuntu ASCII art at
  `/usr/share/hephabuntu/fastfetch_ascii.txt` and a default config
  (`/etc/skel/.config/fastfetch/config.jsonc`, `logo.source` = that
  file, `type: file-raw`) so it renders in *any* terminal; the
  full-colour `fastfetch_full.png` is for image-capable terminals.
- `GRUB_TIMEOUT=0` — headless/remote reboots don't wait at a menu.

## Removed

- **Snap, completely:** snapd purged and pinned out — including from the
  live layer's installed payload, so the installed system is snap-free
  end to end (the installer still boots its own snapshotted snapd in the
  *live* session only, exactly like stock Ubuntu; nothing snap-based is
  installed). Stock snap Firefox replaced by a deb.
- Stock Ubuntu naming in os-release and boot titles.
- **Slimmed image:** non-English locales/language packs and man-page
  i18n removed (English only), documentation bulk stripped (copyright
  files kept), and stock apps outside the manifest purged (LibreOffice)
  — see `slim:*` lines in the compatibility sheet.

## Added (verified in the built image)

Full machine-readable record: `hephabuntu-26.0-compatibility.tsv` on the
Release and `/opt/hephabuntu/compatibility.tsv` on the system.

- Base CLI: `curl`, `openssh-server` (enabled), `zsh` with oh-my-zsh +
  powerlevel10k in `/etc/skel`, JetBrains Mono Nerd Font.
- `gnome-tweaks`.
- Browser: Mozilla Team PPA enabled; **Firefox ESR (deb)** installed
  from it (the PPA's `firefox` package didn't take on 26.04, ESR did).
- fastfetch (apt package on 26.04).
- Docker Engine (`docker-ce`) + `/opt/hephabuntu/stack/compose.yaml`
  (Plex, Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, Open WebUI,
  SearXNG — images pull on first `docker compose up -d`).
- Steam (`steam-installer`).
- RetroArch preconfigured, with the **PS1 core** (beetle-psx)
  preinstalled. PS2/PSP libretro cores are **skipped on 26.04** — resolute
  has no apt packages for them (logged in the compatibility sheet).

## Skipped — logged, with the opt-in where one exists

- GNOME Shell extensions (Burn-My-Windows, Wobbly Windows): no apt
  packages on 26.04 — install manually per [[Manual-Setup]].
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
`security.ubuntu.com` sources are never modified, so `apt update` pulls
exactly what stock 26.04 would. Universe/multiverse are enabled; the one
addition is the Mozilla Team PPA supplying the non-Snap Firefox ESR.
Snap is the only deliberate exception — removed entirely.
