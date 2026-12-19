# Compatibility matrix

The build is **best-effort per version**: everything that genuinely works
for a release is installed, and every skip is logged in the image at
`/opt/hephabuntu/compatibility.tsv` (and copied out beside the ISO as
`hephabuntu-<version>-compatibility.tsv`). The full per-version table —
source of truth for these wiki headlines — is
[`Build/docs/COMPATIBILITY.md`](https://github.com/bAN0NYM0US/Hephabuntu/blob/main/Build/docs/COMPATIBILITY.md)
in the repo.

Headlines:

- **All revisions:** pretty name `Hephabuntu XX`, GRUB timeout 0,
  snapd/snap-store removed and pinned out, native apt Firefox,
  oh-my-zsh + powerlevel10k, fastfetch (+ repo ASCII logo), curl,
  openssh-server, gnome-tweaks, Docker Engine, and the media Compose
  stack (Plex, Prowlarr/Radarr/Sonarr, qBittorrent+Gluetun, SearXNG;
  Open WebUI where the container runtime is new enough).
- **22.04 / 24.04 / 26.04:** closest to the full README manifest —
  Steam, PCSX2 and the GNOME extensions from apt.
- **18.04 / 20.04 (EOL):** archives/PPAs have largely moved or vanished;
  expect logged skips for Steam/PPA-only items. Ubuntu Pro extends
  security updates for these.
- **No apt package anywhere:** ES-DE, DuckStation, PPSSPP, xemu are
  upstream Linux builds — supply `ESDE_URL` (etc.) to the build or install
  per the manual wiki pages. **Xenia** is a Windows build in the manifest
  and is not attempted on Linux.
- **Not pinned in the README:** Strata, Hermes Agent, OpenCode install
  sources aren't specified upstream, so the build takes
  `STRATA_INSTALL_CMD` / `HERMES_INSTALL_CMD` / `OPENCODE_INSTALL_CMD`
  overrides and otherwise logs a skip. AUTOMATIC1111/ComfyUI clone with
  `INSTALL_AI_TOOLS=1`; their GPU dependencies install on first run.
- **Docker Desktop** is opt-in (`INSTALL_DOCKER_DESKTOP=1`); by default
  the identical container stack runs on Docker Engine + Compose, which
  also works headless/in VMs without a user systemd session.
