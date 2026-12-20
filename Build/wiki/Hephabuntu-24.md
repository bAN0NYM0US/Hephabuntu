# Hephabuntu 24 (release 24.0)

Based on **Ubuntu 24.04.5.1 LTS** (Desktop, amd64). The OS reports itself
only as `Hephabuntu 24`; "24.0" names this version's files inside the
unified Hephabuntu v1.0 Release and its ISO filename.

**Status:** built and passed the automated VM smoke test (12/12 checks).
Final rebuild with the current customization (adds the fastfetch default
config), retest, upload, and download-script verification run in sequence
after [[Hephabuntu-22]]; this page is refreshed before the 24.0 files are published in Hephabuntu v1.0.

## Download

```bash
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s -- 24
```

One command → one verified `hephabuntu-24.0-desktop-amd64.iso`. See
[[Installation]].

## Branding and identity

- `/etc/os-release`: `PRETTY_NAME="Hephabuntu 24"`, `NAME="Hephabuntu"`
  (plus a `HEPHABUNTU=24.04` marker). Boot-menu entry titles say
  Hephabuntu 24; installer file paths are never rewritten.
- Ships the repo artwork at `/usr/share/backgrounds/hephabuntu/`
  (`hu_wallpaper.png`, `hu_logo.png`). The repo wallpaper **is** the
  default desktop wallpaper (system dconf default) — every stock Ubuntu
  wallpaper is removed.
- **Terminal:** fastfetch is installed (upstream .deb — apt has no
  fastfetch on 24.04) with the Hephabuntu ASCII art at
  `/usr/share/hephabuntu/fastfetch_ascii.txt`. The final rebuild adds the
  default config (`/etc/skel/.config/fastfetch/config.jsonc`,
  `logo.source` = that file, `type: file-raw`) so it renders in *any*
  terminal; the full-colour `fastfetch_full.png` is for image-capable
  terminals.
- `GRUB_TIMEOUT=0` — 24.04 ships GRUB config fragments only, so the
  build creates `/etc/default/grub` with the timeout. Headless/remote
  reboots don't wait at a menu.

## Removed

- **Snap, completely:** snapd purged and pinned out — including from the
  live layer, so the installed system is snap-free end to end (the
  installer still boots its own snapshotted snapd in the *live* session
  only, exactly like stock Ubuntu; nothing snap-based is installed).
  Stock snap Firefox replaced by a deb.
- Stock Ubuntu naming in os-release and boot titles.

## Added (verified in the built image)

Full machine-readable record: `hephabuntu-24.0-compatibility.tsv` on the
Release and `/opt/hephabuntu/compatibility.tsv` on the system.

- Base CLI: `curl`, `openssh-server` (enabled), `zsh` with oh-my-zsh +
  powerlevel10k in `/etc/skel`, JetBrains Mono Nerd Font.
- `gnome-tweaks`.
- Browser: Mozilla Team PPA enabled; **Firefox ESR (deb)** installed
  from it (the PPA's `firefox` package didn't take on 24.04, ESR did).
- fastfetch (upstream .deb fallback, apt has none on 24.04).
- Docker Engine (`docker-ce`) + `/opt/hephabuntu/stack/compose.yaml`
  (Plex, Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, Open WebUI,
  SearXNG — images pull on first `docker compose up -d`).
- Steam (`steam-installer`).
- RetroArch with PS1/PS2/PSP libretro cores preinstalled and configured
  (lands with the final rebuild in the release sequence).

## Skipped — logged, with the opt-in where one exists

- GNOME Shell extensions (Burn-My-Windows, Wobbly Windows): no apt
  packages on 24.04 — install manually per [[Manual-Setup]].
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
exactly what stock 24.04 would. Universe/multiverse are enabled; the one
addition is the Mozilla Team PPA supplying the non-Snap Firefox ESR.
Snap is the only deliberate exception — removed entirely.
