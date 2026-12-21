#!/usr/bin/env bash
# Hephabuntu customization — the single source of truth.
#
# Runs in two modes with identical results:
#   1. Inside an extracted Ubuntu Desktop ISO rootfs (chroot), driven by
#      build-iso.sh. Detected by $HEPHABUNTU_CHROOT_SRC, or by the marker
#      file /tmp/hephabuntu-build present in the rootfs.
#   2. Standalone on an installed Ubuntu system ("post-install"):
#        sudo UBUNTU_VERSION="$(lsb_release -rs)" ./customize.sh
#      (see docs/MANUAL-BUILD.md)
#
# Required env: UBUNTU_VERSION (e.g. 24.04). HEPPHA_MAJOR is derived from it.
# Optional env:
#   STRICT=1              abort on first failed optional app (default: log+skip)
#   INSTALL_AI_TOOLS=1    clone ComfyUI / AUTOMATIC1111 into /opt (default 0:
#                         multi-GB GPU wheels are a first-run task, see wiki)
#   INSTALL_DOCKER_DESKTOP=1  attempt Docker Desktop .deb instead of Docker
#                         Engine + Compose (default 0: Desktop needs a user
#                         systemd session + KVM; the Compose stack in
#                         /opt/hephabuntu/stack is identical either way)
#   STRATA_INSTALL_CMD / HERMES_INSTALL_CMD / OPENCODE_INSTALL_CMD
#                         commands for apps whose upstream source is not
#                         pinned in the Hephabuntu README. Unset = logged skip.
#   BIOS_DIR                directory of user-supplied RetroArch system
#                         files to copy into /usr/share/libretro/system
#                         (default in ISO builds: $SRC/bios if present)
#
# Every app ends up in /opt/hephabuntu/compatibility.tsv as:
#   name <TAB> INSTALLED|SKIPPED|FAILED <TAB> detail
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive

: "${UBUNTU_VERSION:?set UBUNTU_VERSION, e.g. 24.04}"
MAJOR="${UBUNTU_VERSION%%.*}"          # 18.04 -> 18, 26.04 -> 26
PRETTY="Hephabuntu ${MAJOR}"
SRC="${HEPHABUNTU_CHROOT_SRC:-/tmp/hephabuntu-build}"   # copied-in Build/ tree
LOG_DIR="/var/log/hephabuntu"
OUT_DIR="/opt/hephabuntu"
MATRIX="$OUT_DIR/compatibility.tsv"
mkdir -p "$LOG_DIR" "$OUT_DIR/stack"
LOG="$LOG_DIR/customize-$UBUNTU_VERSION.log"
: > "$MATRIX"
exec > >(tee -a "$LOG") 2>&1

say()  { echo "[hephabuntu:$UBUNTU_VERSION] $*"; }
rec()  { printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}" >> "$MATRIX"; }
skip() { say "SKIP: $1 (${2:-})"; rec "$1" SKIPPED "${2:-}"; [[ "${STRICT:-0}" == 1 ]] && exit 1 || return 0; }
fail() { say "FAIL: $1 (${2:-})"; rec "$1" FAILED "${2:-}"; [[ "${STRICT:-0}" == 1 ]] && exit 1 || return 0; }

# ---------------------------------------------------------------- branding
say "Branding as '$PRETTY'"
if [[ -f /etc/os-release ]]; then
  sed -i -E "s/^PRETTY_NAME=.*/PRETTY_NAME=\"$PRETTY\"/" /etc/os-release
  sed -i -E "s/^NAME=.*/NAME=\"Hephabuntu\"/" /etc/os-release
  grep -q '^HEPHABUNTU=' /etc/os-release || echo "HEPHABUNTU=$UBUNTU_VERSION" >> /etc/os-release
fi
rec "pretty-name" INSTALLED "$PRETTY"

# Faster headless/remote reboots: no GRUB menu delay.
if [[ -f /etc/default/grub ]]; then
  sed -i -E 's/^#?GRUB_TIMEOUT=.*/GRUB_TIMEOUT=0/' /etc/default/grub
  grep -q '^GRUB_TIMEOUT=' /etc/default/grub || echo 'GRUB_TIMEOUT=0' >> /etc/default/grub
  rec "grub-timeout-0" INSTALLED ""
else
  # 24.04+ ships /etc/default/grub.d/ fragments instead of the file.
  printf 'GRUB_TIMEOUT=0\n' > /etc/default/grub
  rec "grub-timeout-0" INSTALLED "created /etc/default/grub (grub.d-only base)"
fi

# Assets shipped in the repo root, when present (ISO build copies them in).
for f in hu_wallpaper.png hu_logo.png; do
  if [[ -f "$SRC/assets/$f" ]]; then
    mkdir -p /usr/share/backgrounds/hephabuntu
    cp "$SRC/assets/$f" "/usr/share/backgrounds/hephabuntu/$f" && rec "asset:$f" INSTALLED ""
  fi
done
if [[ -f /usr/share/backgrounds/hephabuntu/hu_wallpaper.png ]]; then
  # The repo wallpaper IS the desktop default (system-wide dconf default
  # + a gnome-background-properties entry), and every stock wallpaper is
  # removed — one wallpaper, lightest image.
  mkdir -p /etc/dconf/db/local.d /usr/share/gnome-background-properties
  {
    echo "[org/gnome/desktop/background]"
    echo "picture-uri='file:///usr/share/backgrounds/hephabuntu/hu_wallpaper.png'"
    [[ "$MAJOR" -ge 22 ]] && echo "picture-uri-dark='file:///usr/share/backgrounds/hephabuntu/hu_wallpaper.png'"
  } > /etc/dconf/db/local.d/00-hephabuntu-wallpaper
  dconf update >/dev/null 2>&1 || true
  cat > /usr/share/gnome-background-properties/hephabuntu.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">
<wallpapers>
  <wallpaper deleted="false">
    <name>Hephabuntu</name>
    <filename>/usr/share/backgrounds/hephabuntu/hu_wallpaper.png</filename>
    <options>zoom</options>
    <shade_type>solid</shade_type>
    <pcolor>#3a0e2e</pcolor>
    <scolor>#3a0e2e</scolor>
  </wallpaper>
</wallpapers>
EOF
  find /usr/share/backgrounds \( -type f -o -type l \) ! -path '*/hephabuntu/*' -delete 2>/dev/null || true
  find /usr/share/backgrounds -mindepth 1 -type d -empty -delete 2>/dev/null || true
  find /usr/share/gnome-background-properties -type f -name '*.xml' ! -name 'hephabuntu.xml' -delete 2>/dev/null || true
  rec "wallpaper-default" INSTALLED "hu_wallpaper.png is the default; stock wallpapers removed"
fi
if [[ -f "$SRC/assets/fastfetch_ascii.txt" ]]; then
  mkdir -p /usr/share/hephabuntu /etc/skel/.config/fastfetch
  cp "$SRC/assets/fastfetch_ascii.txt" /usr/share/hephabuntu/fastfetch_ascii.txt
  # Default fastfetch config: Hephabuntu ASCII logo (raw file, works in
  # every terminal — unlike the full-colour image, which needs Kitty/
  # Sixel/iTerm2 protocols). Applies to new users via /etc/skel.
  cat > /etc/skel/.config/fastfetch/config.jsonc <<'EOF'
{
    "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
    "logo": {
        "source": "/usr/share/hephabuntu/fastfetch_ascii.txt",
        "type": "file-raw"
    }
}
EOF
  rec "fastfetch-ascii" INSTALLED "/usr/share/hephabuntu/fastfetch_ascii.txt"
fi

# ------------------------------------------------------------- remove snaps
# README: "Stripped snapd, snap-store, and all default Snap packages."
say "Removing snapd/snap-store and pinning snapd out"
cat > /etc/apt/preferences.d/no-snap.pref <<'EOF'
Package: snapd
Pin: release a=*
Pin-Priority: -10
EOF
# Mozilla PPA Firefox .deb must win over the Ubuntu snap transitional package.
cat > /etc/apt/preferences.d/mozilla-firefox.pref <<'EOF'
Package: firefox
Pin: origin ""
Pin-Priority: 1001
EOF
# The stock cdrom.sources embeds the one-time CD signing key inline.
# ISO builds must KEEP it: the installer (subiquity apt.py) treats its
# presence as a new-style ISO and verifies the pool with that key;
# without it the installer falls back to a legacy unsigned file:/cdrom
# source and in-target apt-get update fails NO_PUBKEY. The installer
# removes it from the installed system itself. Post-install runs on a
# real installed system drop it instead (no media attached).
if [[ "${HEPHABUNTU_ISO_BUILD:-0}" == 1 ]]; then
  rec "cdrom-source-keep" INSTALLED "preserved for installer (new-style ISO pool)"
else
  if [[ -f /etc/apt/sources.list.d/cdrom.sources ]]; then
    rm -f /etc/apt/sources.list.d/cdrom.sources
    rec "cdrom-source-removal" INSTALLED ""
  fi
  sed -i '/cdrom/d' /etc/apt/sources.list 2>/dev/null || true
  for f in /etc/apt/sources.list.d/*.list; do [[ -f "$f" ]] && sed -i '/cdrom/d' "$f" || true; done
fi
apt-get update -y || true
# Stock images ship snapd already held; unhold first or apt refuses to touch it.
apt-mark unhold snapd 2>/dev/null || true
apt-get purge -y snapd || true
apt-get purge -y snap-store || true
apt-get purge -y firefox || true
rm -rf /snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true
apt-mark hold snapd 2>/dev/null || true
say "snapd installed after initial purge: $(dpkg -s snapd >/dev/null 2>&1 && echo yes || echo no) (final pass at end of script re-verifies)"

# --------------------------------------------------------------- repositories
apt-get install -y software-properties-common gnupg ca-certificates curl git || fail "base-tools"
for repo in universe multiverse restricted; do
  add-apt-repository -y "$repo" >/dev/null 2>&1 || true
done
if [[ "$MAJOR" -ge 22 ]]; then
  # Native apt Firefox (README) instead of the default Snap.
  add-apt-repository -y ppa:mozillateam/ppa >/dev/null 2>&1 \
    && rec "ppa:mozillateam" INSTALLED "" || skip "ppa:mozillateam" "PPA unavailable for $UBUNTU_VERSION"
fi

# ------------------------------------------------------------ apt(app) loops
try_apt() { # name pkg...
  local name="$1"; shift
  for pkg in "$@"; do
    if apt-get install -y "$pkg" >/dev/null 2>&1 && dpkg -s "$pkg" >/dev/null 2>&1; then
      rec "$name:$pkg" INSTALLED ""; return 0
    fi
    say "  apt miss: $pkg"
  done
  skip "$name" "no working apt package for $pkg on Ubuntu $UBUNTU_VERSION"
}

apt-get update -y || true
say "Base CLI (oh-my-zsh deps, fastfetch, ssh, ...)"
for spec in \
  "cli:curl curl" "cli:openssh-server openssh-server" "cli:zsh zsh" \
  "cli:fastfetch fastfetch" "desktop:gnome-tweaks gnome-tweaks" \
  "ext:burn-my-windows gnome-shell-extension-burn-my-windows" \
  "ext:wobbly-windows gnome-shell-extension-wobbly-windows" \
  "browser:firefox firefox"; do
  # shellcheck disable=SC2086
  try_apt $spec
done
if [[ "$MAJOR" -ge 22 ]] && ! dpkg -s firefox >/dev/null 2>&1; then
  try_apt "browser:firefox-esr" firefox-esr || true
fi
# fastfetch only entered the Ubuntu archive recently (absent on <=24.04);
# fall back to the upstream .deb where apt has no package.
if ! dpkg -s fastfetch >/dev/null 2>&1; then
  ff_url="${FASTFETCH_DEB_URL:-https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-amd64.deb}"
  if curl -fsSL -o /tmp/fastfetch.deb "$ff_url" && apt-get install -y /tmp/fastfetch.deb >/dev/null 2>&1 && dpkg -s fastfetch >/dev/null 2>&1; then
    rec "cli:fastfetch:deb" INSTALLED "$ff_url"
  else
    skip "cli:fastfetch:deb" "upstream .deb download/install failed"
  fi
fi
# No fastfetch binary on older releases (bionic/focal glibc): fall back
# to neofetch and expose it as `fastfetch`, so the terminal still shows
# the Hephabuntu ASCII art (default fastfetch config points at the same
# file; neofetch reads .txt sources as ASCII art).
if ! dpkg -s fastfetch >/dev/null 2>&1 && ! command -v fastfetch >/dev/null 2>&1; then
  if apt-get install -y neofetch >/dev/null 2>&1 && command -v neofetch >/dev/null 2>&1; then
    rec "cli:neofetch-fallback" INSTALLED "apt neofetch"
  elif curl -fsSL -o /usr/local/bin/neofetch https://raw.githubusercontent.com/dylanaraps/neofetch/master/neofetch && chmod +x /usr/local/bin/neofetch; then
    rec "cli:neofetch-fallback" INSTALLED "upstream neofetch script"
  else
    skip "cli:neofetch-fallback" "apt + upstream script both failed"
  fi
  if command -v neofetch >/dev/null 2>&1; then
    printf '#!/bin/sh\nexec neofetch --source /usr/share/hephabuntu/fastfetch_ascii.txt "$@"\n' > /usr/local/bin/fastfetch
    chmod +x /usr/local/bin/fastfetch
    rec "cli:fastfetch-wrapper" INSTALLED "neofetch --source fastfetch_ascii.txt"
  fi
fi
if dpkg -s openssh-server >/dev/null 2>&1; then
  systemctl enable ssh >/dev/null 2>&1 || systemctl enable openssh-server >/dev/null 2>&1 || true
fi

# ------------------------------------------------------ oh-my-zsh + p10k + fonts
if [[ -d /etc/skel/.oh-my-zsh ]] || git clone --depth=1 -q https://github.com/ohmyzsh/ohmyzsh.git /etc/skel/.oh-my-zsh 2>/dev/null; then
  rec "oh-my-zsh" INSTALLED "/etc/skel/.oh-my-zsh"
  git clone --depth=1 -q https://github.com/romkatv/powerlevel10k.git /etc/skel/.oh-my-zsh/custom/themes/powerlevel10k 2>/dev/null \
    && rec "powerlevel10k" INSTALLED "" || skip "powerlevel10k" "git clone failed"
  [[ -f /etc/skel/.zshrc ]] || cp /etc/skel/.oh-my-zsh/templates/zshrc.zsh-template /etc/skel/.zshrc 2>/dev/null || true
  sed -i 's/^ZSH_THEME=".*"/ZSH_THEME="powerlevel10k\/powerlevel10k"/' /etc/skel/.zshrc 2>/dev/null || true
else
  skip "oh-my-zsh" "git clone failed (network?)"
fi
try_apt "fonts:nerd-fonts" fonts-jetbrains-mono fonts-firacode fonts-hack-nerd fonts-nerd-fonts-hack 2>/dev/null || true

# --------------------------------------------------------------------- Docker
say "Docker (Engine + Compose; stack definitions in /opt/hephabuntu/stack)"
docker_stack() {
  mkdir -p "$OUT_DIR/stack" /srv/hephabuntu/{media,downloads,appdata}
  cat > "$OUT_DIR/stack/compose.yaml" <<'EOF'
# Hephabuntu media/AI stack — `docker compose up -d` then pull on first run.
# qBittorrent+Gluetun: put your VPN provider settings in stack/.env first.
services:
  plex:      { image: lscr.io/linuxserver/plex:latest,       container_name: plex,      restart: unless-stopped, network_mode: host, volumes: ["/srv/hephabuntu/media:/media"] }
  prowlarr:  { image: lscr.io/linuxserver/prowlarr:latest,   container_name: prowlarr,  restart: unless-stopped, ports: ["9696:9696"], volumes: ["/srv/hephabuntu/appdata/prowlarr:/config"] }
  radarr:    { image: lscr.io/linuxserver/radarr:latest,     container_name: radarr,    restart: unless-stopped, ports: ["7878:7878"], volumes: ["/srv/hephabuntu/appdata/radarr:/config", "/srv/hephabuntu/media:/media", "/srv/hephabuntu/downloads:/downloads"] }
  sonarr:    { image: lscr.io/linuxserver/sonarr:latest,     container_name: sonarr,    restart: unless-stopped, ports: ["8989:8989"], volumes: ["/srv/hephabuntu/appdata/sonarr:/config", "/srv/hephabuntu/media:/media", "/srv/hephabuntu/downloads:/downloads"] }
  gluetun:   { image: qmcgaw/gluetun:latest,                 container_name: gluetun,   restart: unless-stopped, cap_add: [NET_ADMIN], ports: ["8080:8080"] }
  qbittorrent: { image: lscr.io/linuxserver/qbittorrent:latest, container_name: qbittorrent, restart: unless-stopped, depends_on: [gluetun], network_mode: "service:gluetun", volumes: ["/srv/hephabuntu/downloads:/downloads"] }
  open-webui: { image: ghcr.io/open-webui/open-webui:main,   container_name: open-webui, restart: unless-stopped, ports: ["3000:8080"], volumes: ["/srv/hephabuntu/appdata/open-webui:/app/backend/data"] }
  searxng:   { image: searxng/searxng:latest,                container_name: searxng,   restart: unless-stopped, ports: ["8888:8080"], volumes: ["/srv/hephabuntu/appdata/searxng:/etc/searxng"] }
EOF
  rec "docker-stack:compose" INSTALLED "$OUT_DIR/stack/compose.yaml"
}
docker_stack
if [[ "${INSTALL_DOCKER_DESKTOP:-0}" == 1 ]]; then
  dekho_url="${DOCKER_DESKTOP_DEB_URL:-https://desktop.docker.com/linux/main/amd64/docker-desktop-amd64.deb}"
  if curl -fsSL -o /tmp/docker-desktop.deb "$dekho_url" && apt-get install -y /tmp/docker-desktop.deb >/dev/null 2>&1; then
    rec "docker-desktop" INSTALLED ""
  else skip "docker-desktop" "deb install failed; Engine+Compose used"; fi
fi
if ! dpkg -s docker-ce >/dev/null 2>&1; then
  # Casper creates the live-session user with GID 999; docker's postinst
  # otherwise claims 999 for the docker group (system groups allocate
  # downward) and breaks live user creation on older rootfses (22.04).
  # Pre-create the group at 1001 so the package postinst keeps it.
  if ! getent group docker >/dev/null 2>&1; then
    groupadd -g 1001 docker 2>/dev/null || groupadd docker 2>/dev/null || true
  elif [[ "$(getent group docker | cut -d: -f3)" == 999 && -f /tmp/hephabuntu-build ]]; then
    groupmod -g 1001 docker 2>/dev/null || true
  fi
  # Docker CE apt repo (best effort per release), falling back to docker.io.
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL "https://download.docker.com/linux/ubuntu/gpg" -o /etc/apt/keyrings/docker.asc 2>/dev/null \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(lsb_release -cs 2>/dev/null || echo $UBUNTU_VERSION) stable" > /etc/apt/sources.list.d/docker.list \
    && apt-get update -y >/dev/null 2>&1 || true
fi
try_apt "docker:engine" docker-ce docker.io \
  && { systemctl enable docker >/dev/null 2>&1 || true; id -u ubuntu >/dev/null 2>&1 && usermod -aG docker ubuntu 2>/dev/null || true; }

# ---------------------------------------------------------------------- Steam
dpkg --add-architecture i386 2>/dev/null || true
apt-get update -y >/dev/null 2>&1 || true
echo "steam steam/question select \"I agree\"" | debconf-set-selections 2>/dev/null || true
try_apt "steam" steam-installer steam

# ------------------------------------------------------------------ Emulation
# RetroArch is the only emulator stack (by design — no standalone
# emulators, no ES-DE): PS1/PS2/PSP libretro cores preinstalled and a
# ready default config (core/info/system dirs pointed at the apt layout).
apt-get purge -y pcsx2 ppsspp duckstation xemu >/dev/null 2>&1 || true
rm -f /opt/hephabuntu/ES-DE.AppImage 2>/dev/null || true
try_apt "emu:retroarch" retroarch
try_apt "emu:core-ps1" libretro-beetle-psx libretro-mednafen-psx
try_apt "emu:core-ps2" libretro-pcsx2 libretro-playstation2
try_apt "emu:core-psp" libretro-ppsspp
ra_triplet="$(dpkg --print-architecture 2>/dev/null || echo amd64)-linux-gnu"
mkdir -p /usr/share/libretro/system /etc/skel/.config/retroarch
cat > /etc/skel/.config/retroarch/retroarch.cfg <<EOF
# Hephabuntu default RetroArch config (copied to new users from /etc/skel)
system_directory = "/usr/share/libretro/system"
libretro_directory = "/usr/lib/$ra_triplet/libretro"
libretro_info_path = "/usr/share/libretro/info"
EOF
# Core system files, only when supplied at build time (BIOS_DIR env, or
# $SRC/bios in the ISO build) — the build never fetches them itself.
bios_src="${BIOS_DIR:-$SRC/bios}"
if [[ -d "$bios_src" ]] && compgen -G "$bios_src/*" >/dev/null; then
  cp -f "$bios_src"/* /usr/share/libretro/system/ 2>/dev/null \
    && rec "emu:system-files" INSTALLED "$bios_src" \
    || skip "emu:system-files" "copy from $bios_src failed"
else
  skip "emu:system-files" "no system files supplied at build time (BIOS_DIR / assets bios/)"
fi

# ------------------------------------------------------- AI / agent ecosystem
# Sources for Strata/Hermes/OpenCode are not pinned in the README, so they are
# command-overridable. AUTOMATIC1111/ComfyUI are cloned only on request
# (GPU wheel installs are first-run work, documented in the wiki).
[[ -n "${OPENCODE_INSTALL_CMD:-}" ]] && eval "$OPENCODE_INSTALL_CMD" >/dev/null 2>&1 \
  && rec "opencode" INSTALLED "custom cmd" || skip "opencode" "set OPENCODE_INSTALL_CMD (e.g. curl -fsSL https://opencode.ai/install | bash)"
[[ -n "${HERMES_INSTALL_CMD:-}" ]] && eval "$HERMES_INSTALL_CMD" >/dev/null 2>&1 \
  && rec "hermes-agent" INSTALLED "custom cmd" || skip "hermes-agent" "set HERMES_INSTALL_CMD; upstream not pinned in README"
[[ -n "${STRATA_INSTALL_CMD:-}" ]] && eval "$STRATA_INSTALL_CMD" >/dev/null 2>&1 \
  && rec "strata" INSTALLED "custom cmd" || skip "strata" "set STRATA_INSTALL_CMD; upstream not pinned in README"
if [[ "${INSTALL_AI_TOOLS:-0}" == 1 ]]; then
  mkdir -p /opt/hephabuntu/ai
  git clone --depth=1 -q https://github.com/comfyanonymous/ComfyUI /opt/hephabuntu/ai/ComfyUI 2>/dev/null \
    && rec "comfyui" INSTALLED "clone only; install GPU reqs on first run" || skip "comfyui" "clone failed"
  git clone --depth=1 -q https://github.com/AUTOMATIC1111/stable-diffusion-webui /opt/hephabuntu/ai/AUTOMATIC1111 2>/dev/null \
    && rec "automatic1111" INSTALLED "clone only; install GPU reqs on first run" || skip "automatic1111" "clone failed"
else
  skip "comfyui" "INSTALL_AI_TOOLS=1 for clone; GPU deps are first-run (wiki)"
  skip "automatic1111" "INSTALL_AI_TOOLS=1 for clone; GPU deps are first-run (wiki)"
fi

# --------------------------------------------------------------------- slimming
# Lightest image that still has everything Hephabuntu uses: non-English
# locales/language packs, documentation bulk, and stock desktop apps
# that are not in the manifest (LibreOffice, Thunderbird, GNOME games)
# are removed. Stock wallpapers go in the assets block above.
say "Slimming: English locales only, doc bulk, unused stock apps"
for p in $(dpkg-query -W -f='${Package}\n' 'language-pack-*' 2>/dev/null | grep -v -E -- '-en$|-en-|^language-pack-en' || true); do
  apt-get purge -y "$p" >/dev/null 2>&1 || true
done
find /usr/share/locale -mindepth 1 -maxdepth 1 -type d ! -name 'en*' -exec rm -rf {} + 2>/dev/null || true
find /usr/share/i18n/locales -type f ! -name 'en_*' ! -name 'C' ! -name 'POSIX' -delete 2>/dev/null || true
find /usr/share/man -mindepth 1 -maxdepth 1 -type d ! -name 'man*' ! -name 'en*' -exec rm -rf {} + 2>/dev/null || true
rec "slim:locales" INSTALLED "en only (language packs, locale data, man i18n removed)"
# Documentation bulk (copyright files stay — legally required to ship).
find /usr/share/doc -type f \( -name 'changelog*.gz' -o -name 'changelog*.html' -o -name 'README*' -o -name '*.txt' \) -delete 2>/dev/null || true
rec "slim:docs" INSTALLED "changelogs/readmes removed, copyright kept"
slim_pkgs=""
for c in libreoffice thunderbird aisleriot gnome-mahjongg gnome-mines gnome-sudoku quadrapassel gnome-klotski gnome-taquin gnome-robots gnome-tetravex five-or-more; do
  dpkg -s "$c" >/dev/null 2>&1 && slim_pkgs="$slim_pkgs $c"
done
for pat in 'libreoffice-*' 'thunderbird-*'; do
  for p in $(dpkg-query -W -f='${Package}\n' "$pat" 2>/dev/null || true); do
    dpkg -s "$p" >/dev/null 2>&1 && slim_pkgs="$slim_pkgs $p"
  done
done
if [[ -n "${slim_pkgs// /}" ]]; then
  apt-get purge -y $slim_pkgs >/dev/null 2>&1 || true
  apt-get autoremove -y >/dev/null 2>&1 || true
  rec "slim:stock-apps" INSTALLED "purged:${slim_pkgs}"
else
  rec "slim:stock-apps" SKIPPED "none present"
fi

# ------------------------------------------------- first-boot identifiers
# Nothing machine-specific from the build container may ship: SSH host
# keys, machine-id and the systemd random seed are regenerated uniquely
# on first boot; the ssl-cert snakeoil pair (throwaway dev SSL only) is
# dropped instead of shared by every install.
say "Clearing first-boot identifiers (ssh host keys, machine-id, random seed, snakeoil)"
rm -f /etc/ssh/ssh_host_* /var/lib/systemd/random-seed
: > /etc/machine-id
# Ubuntu's ssh.service runs sshd directly (no init-script keygen), and
# apt won't re-run the openssh postinst for an already-installed package,
# so generate any missing host keys at service start instead.
mkdir -p /etc/systemd/system/ssh.service.d
cat > /etc/systemd/system/ssh.service.d/10-hephabuntu-hostkeys.conf <<'EOF'
[Service]
ExecStartPre=
ExecStartPre=/usr/bin/ssh-keygen -A
ExecStartPre=/usr/sbin/sshd -t
EOF
rm -f /var/lib/dbus/machine-id 2>/dev/null || true
find /etc/ssl/certs -type l -lname 'ssl-cert-snakeoil.pem' -delete 2>/dev/null || true
rm -f /etc/ssl/certs/ssl-cert-snakeoil.pem /etc/ssl/private/ssl-cert-snakeoil.key
find /var/log/journal -type f -delete 2>/dev/null || true
rec "first-boot-ids" INSTALLED "ssh host keys, machine-id, random-seed, snakeoil cleared"

# --------------------------------------------------------------------- finish
# Final snap pass: later installs can re-pull snapd as a dependency.
say "Final snapd removal pass"
apt-mark unhold snapd 2>/dev/null || true
apt-get purge -y snapd || true
apt-get purge -y snap-store || true
rm -rf /snap /var/lib/snapd /var/cache/snapd 2>/dev/null || true
apt-mark hold snapd 2>/dev/null || true
if dpkg -s snapd >/dev/null 2>&1; then
  fail "snapd-removal" "snapd still installed after all installs"
else
  rec "snapd-removal" INSTALLED ""
fi
apt-get clean >/dev/null 2>&1 || true
rm -rf /var/lib/apt/lists/* 2>/dev/null || true
say "Done. Compatibility matrix: $MATRIX"
cat "$MATRIX"
