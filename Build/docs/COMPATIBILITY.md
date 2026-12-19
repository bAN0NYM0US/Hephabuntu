# Compatibility matrix — expectations per Hephabuntu revision

The authoritative per-build record is generated during customization:
`/opt/hephabuntu/compatibility.tsv` inside every ISO (copied out next to the
ISO as `hephabuntu-<version>-compatibility.tsv`). This page documents what
the build *attempts* per version and why some entries are expected skips.

Legend: **●** attempted from apt/upstream for that version · **○** scripted
but expected-skip/needs a URL or install command · **✕** not attempted on
Linux for that version.

| App / item | 18 (18.04) | 20 (20.04) | 22 (22.04) | 24 (24.04) | 26 (26.04) | Notes |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| Pretty name `Hephabuntu XX` | ● | ● | ● | ● | ● | `PRETTY_NAME` in `/etc/os-release` |
| GRUB timeout 0 | ● | ● | ● | ● | ● | Faster headless/remote reboot |
| snapd / snap-store removed | ● | ● | ● | ● | ● | Purged + apt-pinned to -10 |
| Firefox (native apt) | ● | ● | ● | ● | ● | Mozilla PPA ≥22.04; deb on 18/20 |
| Universe/Multiverse/Restricted | ● | ● | ● | ● | ● | `add-apt-repository` |
| oh-my-zsh + powerlevel10k | ● | ● | ● | ● | ● | Cloned into `/etc/skel` |
| Nerd Fonts | ● | ● | ● | ● | ● | apt font packages, best effort |
| fastfetch + included ASCII logo | ● | ● | ● | ● | ● | Logo copied to `/usr/share/hephabuntu/` |
| curl, openssh-server, zsh | ● | ● | ● | ● | ● | ssh service enabled |
| gnome-tweaks | ● | ● | ● | ● | ● | |
| Burn My Windows / Wobbly Windows extensions | ○ | ○ | ● | ● | ● | apt names vary by release |
| Docker Engine / docker.io | ● | ● | ● | ● | ● | Docker CE repo, `docker.io` fallback |
| Docker Desktop (.deb) | ○ | ○ | ○ | ○ | ○ | Opt-in `INSTALL_DOCKER_DESKTOP=1`; needs user systemd/KVM |
| Plex (container) | ● | ● | ● | ● | ● | Compose file installed; image pulled on first `up` |
| Prowlarr / Radarr / Sonarr (containers) | ● | ● | ● | ● | ● | Compose file installed |
| qBittorrent + Gluetun (containers) | ● | ● | ● | ● | ● | Set VPN env in `stack/.env` |
| Open WebUI (container) | ○ | ○ | ● | ● | ● | Needs a recent Docker/glibc in practice |
| SearXNG (container) | ● | ● | ● | ● | ● | Compose file installed |
| Steam | ○ | ● | ● | ● | ● | Multiverse `steam-installer`, i386 enabled |
| ES-DE | ○ | ○ | ○ | ○ | ○ | No apt package: set `ESDE_URL` to the official Linux build |
| DuckStation (PS1) | ○ | ○ | ○ | ○ | ○ | No apt package: upstream Linux build/Flatpak |
| PCSX2 (PS2) | ○ | ○ | ○ | ● | ● | apt where available |
| PPSSPP (PSP) | ○ | ○ | ○ | ○ | ○ | Upstream Linux build/Flatpak |
| xemu (Original Xbox) | ○ | ○ | ○ | ○ | ○ | Upstream Linux build |
| Xenia (Xbox 360) | ✕ | ✕ | ✕ | ✕ | ✕ | Windows build in the manifest; not attempted on Linux |
| Strata (local LLM backend) | ○ | ○ | ○ | ○ | ○ | Upstream not pinned in README: set `STRATA_INSTALL_CMD` |
| OpenCode | ○ | ○ | ○ | ○ | ○ | Set `OPENCODE_INSTALL_CMD`, e.g. the official installer |
| Hermes Agent | ○ | ○ | ○ | ○ | ○ | Set `HERMES_INSTALL_CMD`; upstream not pinned in README |
| AUTOMATIC1111 | ○ | ○ | ○ | ○ | ○ | `INSTALL_AI_TOOLS=1` clones; GPU deps on first run |
| ComfyUI | ○ | ○ | ○ | ○ | ○ | `INSTALL_AI_TOOLS=1` clones; GPU deps on first run |

18.04/20.04 are end-of-life (EOL standard support; Ubuntu Pro extends
updates). Their package archives and most third-party PPAs have moved to
`old-releases.ubuntu.com` or been dropped, so several ● attempts on those
rows are expected to degrade with a logged `SKIPPED` line — the build never
fails wholesale because one optional app is missing (`STRICT=1` restores
fail-fast behaviour for CI).
