# Compatibility matrix

The build is **best-effort per version**: everything that genuinely works
for a release is installed, and every skip is logged in the image at
`/opt/hephabuntu/compatibility.tsv` (and copied to the Release as
`hephabuntu-<X.0>-compatibility.tsv`). Each version's wiki page is the
human-readable record of its build — what was branded, removed, added,
tweaked, attempted, and skipped:

- [[Hephabuntu-18]] — Ubuntu 18.04.6 base
- [[Hephabuntu-20]] — Ubuntu 20.04.6 base
- [[Hephabuntu-22]] — Ubuntu 22.04.5 base
- [[Hephabuntu-24]] — Ubuntu 24.04.5.1 base
- [[Hephabuntu-26]] — Ubuntu 26.04.1 base

The full per-version expectations also live in
[`Build/docs/COMPATIBILITY.md`](https://github.com/bAN0NYM0US/Hephabuntu/blob/main/Build/docs/COMPATIBILITY.md)
in the repo.

Headlines:

- **All revisions:** pretty name `Hephabuntu XX` (every version's files
  live in the single Hephabuntu v1.0 Release; `.0` is only in ISO
  filenames), repo wallpaper/logo
  shipped, fastfetch with the Hephabuntu ASCII logo as the default
  terminal art (binary via apt where available, upstream .deb fallback),
  GRUB timeout 0, snapd fully removed and pinned out, native deb
  Firefox (ESR via the Mozilla Team PPA on 22.04+), curl, openssh-server,
  zsh + oh-my-zsh + powerlevel10k, gnome-tweaks, JetBrains Mono Nerd
  Font, Docker Engine, and the media Compose stack (Plex,
  Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, Open WebUI, SearXNG).
- **Slim image:** the repo wallpaper is the only wallpaper (stock ones
  removed), English locales only, documentation bulk stripped, and stock
  apps outside the manifest (LibreOffice, Thunderbird, GNOME games)
  purged — the lightest image that still ships everything in use.
- **22.04 / 24.04 / 26.04:** also Steam from apt (verified in the built
  images). RetroArch with PS1/PS2/PSP cores lands with the final
  rebuilds in the release sequence.
- **18.04 / 20.04 (EOL):** archives still serve both releases, so base
  packages install normally; expect logged skips for anything
  PPA/recent-only (e.g. the fastfetch binary — the ASCII config still
  ships). Ubuntu Pro extends security updates for these.
- **Emulation is RetroArch-only by design:** PS1/PS2/PSP libretro cores
  preinstalled and configured out of the box; standalone emulators and
  ES-DE are intentionally not included. The GNOME Shell extensions
  (Burn-My-Windows, Wobbly Windows) have no apt packages on these
  releases and are manual installs (see [[Manual-Setup]]).
- **Not pinned in the README:** Strata, Hermes Agent, OpenCode install
  sources aren't specified upstream, so the build takes
  `STRATA_INSTALL_CMD` / `HERMES_INSTALL_CMD` / `OPENCODE_INSTALL_CMD`
  overrides and otherwise logs a skip. AUTOMATIC1111/ComfyUI clone with
  `INSTALL_AI_TOOLS=1`; their GPU dependencies install on first run.
- **Docker Desktop** is opt-in (`INSTALL_DOCKER_DESKTOP=1`); by default
  the identical container stack runs on Docker Engine + Compose, which
  also works headless/in VMs without a user systemd session.
- **Updates:** official Ubuntu archives are never modified — only
  snap is removed, deliberately and completely.
