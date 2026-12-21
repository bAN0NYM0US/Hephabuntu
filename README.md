
![Hephabuntu Banner](https://i.imgur.com/C0wRvS0.png)
# Hephabuntu

> **Hephaestus Ubuntu** — Built for Homelab, Local AI, & Remote Gaming.

[![Base: Ubuntu](https://img.shields.io/badge/Base-Ubuntu%20LTS-E95420?style=flat-square&logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![Focus: Homelab](https://img.shields.io/badge/Focus-Homelab%20%26%20Self--Hosted-D94E1F?style=flat-square&logo=linux&logoColor=white)](#)
[![Containers](https://img.shields.io/badge/Stack-Docker%20%7C%20Systemd%20%7C%20ZFS-2496ED?style=flat-square&logo=docker&logoColor=white)](#)
[![YouTube](https://img.shields.io/badge/YouTube-Subscribe-FF0000?style=flat-square&logo=youtube&logoColor=white)](https://www.youtube.com/@frozennorthproductions)
[![Discord](https://img.shields.io/badge/Discord-Join%20Community-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/nW6XkHmd3W)
[![License: Unlicense](https://img.shields.io/badge/license-Unlicense-blue.svg?style=flat-square)](LICENSE)

[Project page](https://bAN0NYM0US.github.io/Hephabuntu/) · [Wiki](https://github.com/bAN0NYM0US/Hephabuntu/wiki)

---

## Overview

In Greek mythology, Hephaestus was the divine smith who engineered automated machines to carry out complex tasks. **Hephabuntu** brings that spirit of mythological automation to Linux. Serving as your digital anvil, this Ubuntu-based OS provides a pre-configured, Snap-free foundation for architecting, scripting, and managing a self-hosted stack.

Built originally to eliminate the headache of rebuilding a homelab from scratch after trial-and-error breakage, Hephabuntu is tailored for running an automated media server, local LLM/Agent hub, and remote gaming rig accessed seamlessly from **macOS, iOS, and iPadOS** over **Tailscale**.

---

## Download the ISO (one command)

GitHub limits each release file to < 2 GiB, so ISOs ship as split parts on [Releases](https://github.com/bAN0NYM0US/Hephabuntu/releases) — but you only ever handle the single assembled ISO. The [`download.sh`](download.sh) script at the root of this repo fetches every part for your version, verifies the SHA256 checksums, and reassembles the one ISO file:

[![Download Hephabuntu ISOs](https://img.shields.io/badge/Download-Hephabuntu%20ISOs-C95420?style=for-the-badge&logo=ubuntu&logoColor=white)](https://github.com/bAN0NYM0US/Hephabuntu/releases/latest)

```bash
# Pick your version (18 / 20 / 22 / 24 / 26) from the menu —
# or pass one directly, e.g. `bash -s -- 26` instead of plain `bash -s`
curl -fsSL https://raw.githubusercontent.com/bAN0NYM0US/Hephabuntu/main/download.sh | bash -s
```

All versions' files live in the single **Hephabuntu v1.0** Release — one downloader for all of them: omit the version (`bash -s` with no argument) in a terminal and you'll get a menu to pick which version to download. Prefer not to pipe a script into bash? Clone the repo and run `./download.sh 26` instead — same script, same result. Manual part-by-part assembly instructions (and checksums) are in the [wiki's Installation page](https://github.com/bAN0NYM0US/Hephabuntu/wiki/Installation).

---

## Precompiled ISO

> **Security Note:** For security reasons, you should never blindly trust a precompiled ISO from GitHub without verification. If you prefer to build from an official upstream image, follow the **Manual Setup** guide below.

### Downloads

| Release | Base | Support | Ubuntu Pro | Link |
| :--- | :--- | :--- | :--- | :--- |
| **Hephabuntu 26** | Ubuntu 26.04 LTS | 2031 | 2036 | [Download](https://releases.ubuntu.com/26.04/) |
| **Hephabuntu 24** | Ubuntu 24.04 LTS | 2029 | 2034 | [Download](https://releases.ubuntu.com/24.04/) |
| **Hephabuntu 22** | Ubuntu 22.04 LTS | 2027 | 2032 | [Download](https://releases.ubuntu.com/22.04/) |
| **Hephabuntu 20** | Ubuntu 20.04 LTS | Expired | 2030 | [Download](https://releases.ubuntu.com/20.04/) |
| **Hephabuntu 18** | Ubuntu 18.04 LTS | Expired | 2028 | [Download](https://releases.ubuntu.com/18.04/) |

### Ubuntu Pro

This is completely optional, but in order to get the extended support from Ubuntu Pro, you must create a [Ubuntu One Account](https://login.ubuntu.com), and then sign up for the free [Ubuntu Pro License](https://ubuntu.com/pro/subscribe) for personal use. Once you have the token from your [Ubuntu Pro Dashboard](https://ubuntu.com/pro/dashboard), you can open Terminal in Hephabuntu, and enter the following command, replacing the "x" with your actual token.

`sudo pro attach xxxxxxxxxxxxxxxxxxxxxxxxxxxxx`

---

## Building It Yourself

The full open-source build system lives in [`Build/`](Build/README.md): one
customization script builds every revision from its official Ubuntu Desktop
ISO — **Hephabuntu 18** (18.04), **20** (20.04), **22** (22.04), **24** (24.04),
and **26** (26.04) — with the pretty name set to `Hephabuntu XX`. Build,
VM-test, and release instructions (scripted and manual/no-script) are in
`Build/`, [`Build/docs/MANUAL-BUILD.md`](Build/docs/MANUAL-BUILD.md), and the
[project Wiki](https://github.com/bAN0NYM0US/Hephabuntu/wiki). Finished ISOs
ship as split parts on [Releases](https://github.com/bAN0NYM0US/Hephabuntu/releases)
(GitHub caps each release file at < 2 GiB), never as git commits.

---

## System Manifest & Changelog

### Added

* **AI & Automation**
  * **Strata** — Local LLM inference backend
  * **OpenCode** - Self-hosted coding agent
  * **Open WebUI** — Self-hosted AI chat interface
  * **Hermes Agent** — Autonomous task & workflow runner
  * **SearXNG** — Privacy-respecting local metasearch engine
  * **Automatic1111** - Local image generation
  * **ComfyUI** - Local video generation
* **Media & Docker Stack (`Docker Desktop`)**
  * **Plex Media Server** — Media streaming server
  * **Prowlarr, Radarr, Sonarr** — Automated media indexers and managers
  * **qBittorrent + Gluetun** — VPN-tunneled torrent client
* **Gaming & Emulation**
  * **Steam** & **Sunshine** — PC gaming & self-hosted game stream host
  * **RetroArch** — preconfigured, with **PS1, PS2, and PSP** libretro cores preinstalled
* **Desktop, Shell & Repositories**
  * **Terminal & CLI:** `oh-my-zsh`, `powerlevel10k`, `Nerd Fonts`, `fastfetch`, `curl`, `openssh-server`
  * **GNOME Customization:** `gnome-tweaks`, GNOME Shell Extensions (*Burn My Windows*, *Wobbly Windows*)
  * **Packages & PPAs:** Universe PPA, Multiverse PPA, Mozilla PPA, native `apt` Firefox

### Changed
* Removed GRUB boot menu timeout for faster headless/remote reboots.
* Updated OS branding/pretty name to **`Hephabuntu 26`**.

### Removed
* Stripped `snapd`, `snap-store`, and all default Snap packages.

### Roadmap / To-Do
* [ ] Custom system cursor theme
* [ ] Finalize GNOME Tweaks & Extension profiles
* [ ] Custom Hephabuntu desktop wallpaper & boot logo
* [ ] Pre-configured virtual/headless display dummy profile (for Moonlight streaming without a physical monitor)

---

## Manual Setup Guide

If you want to build Hephabuntu yourself from a clean upstream image, choose between two tracks:

* **Stability (Recommended):** Based on **Ubuntu 26.04 LTS**. Matches the precompiled ISO target—ideal for daily driving and reliable 24/7 homelab uptime.
* **Bleeding Edge:** Based on **Ubuntu Current (Daily/Beta)** with Mainline kernels. Expect bugs, breaking updates, possible system instability, or drunk-texting your ex. Use strictly for testing.

### 1. Base Image Downloads

| Track | Base Image | Kernel |
| :--- | :--- | :--- |
| **Stability** | [Ubuntu 26.04 LTS (Resolute)](https://cdimage.ubuntu.com/releases/resolute/release) | Stock Ubuntu LTS Kernel |
| **Bleeding Edge** | [Ubuntu Current Daily Live](https://cdimage.ubuntu.com/daily-live/current) | [Ubuntu Mainline Kernel](https://kernel.ubuntu.com/mainline/daily/current) |

### 2. Base OS Installation
1. Download your preferred ISO from the table above.
2. Flash the ISO to a USB drive using **Rufus** (Windows) or **balenaEtcher** (macOS/Linux).
3. Boot from the Live USB.
4. Run the installer and select **ZFS without encryption** *(Tip: Use LUKS encryption if you have physical/KVM access to enter the passphrase on reboot)*.

### 3. Mainline Kernel Installation *(Bleeding Edge Track Only)*
Download the latest Mainline `image`, `headers`, and `modules` `.deb` packages into `~/Downloads`, then install and update GRUB:

```bash
cd ~/Downloads
sudo dpkg -i *.deb
sudo update-initramfs -u
sudo update-grub
sudo reboot
