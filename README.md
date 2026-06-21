# Hephabuntu
Hephaestus Ubuntu - Built for Homelab

![alt text](https://i.imgur.com/9IaPBCc.jpeg)

# Info
  In Greek mythology, Hephaestus was the divine inventor machines engineered to carry out complex tasks.
  Hyphabuntu brings the spirit of mythological automation. Just as Hephaestus used his forge to build automated creations for the gods.
  This Ubuntu-based OS serves as your digital anvil: a reliable foundation where you can architect, script, and manage your own powerful automated smart.

----
# Precompiled ISO:
  Linked below is the precompiled ISO I personally use, but obviously for security sake, you should never trust a random ISO off of Github without proper testing. So I've included the manual installation process further down if you wish to build the OS yourself using the vanilla Ubuntu release as your base.
----

  
# Downloads
MD5: Placeholder - ISO is not yet refinded for release
## [Hyphabuntu 26.04](https://ubuntu.com)

# Changelog

### Added
  - fastfetch
  - gnome tweaks
  - gnome shell extensions
  - universe ppa
  - multiverse ppa
  - mozilla ppa
  - apt firefox

### Changed
  - grub timeout removed
  - os fancy name "Hyphabuntu 26"

### Removed
  - snap packages
  - snapd
  - snap-store

### To do
  - default theme
  - cursor
  - gnome tweaks
  - gnome extensions
  - wallpaper
  - logo



----

# Manual Setup

## You have two options, Bleeding Edge, or Stability. The precompiled ISO is the Stability build based off of Ubuntu LTS. Bleeding edge is purely manual and based off of Ubuntu Current (Beta Releases). With the latter, there will be bugs, possible complete system malfunction, drunk texting your ex, anything is possible really. Use with caution. Only recreate Bleeding Edge if you insist on running the absolute newest untested updates for development. Stabilty is for daily driving.

### Bleeding Edge
  - ### [Ubuntu Current](https://cdimage.ubuntu.com/daily-live/current)
  - ### [Mainline Kernel](https://kernel.ubuntu.com/mainline/daily/current)
    
### Stability
  - ### [Ubuntu LTS](https://cdimage.ubuntu.com/releases/resolute/release)

### Install
  - Download Ubuntu LTS or Current
  - Create USB Installer
    - Rufus (Windows)
    - Etcher (macOS/Linux)
  - Boot Live USB
  - Install using ZFS without encryption (Use LUX if you have a KVM)

### Kernel (Ubuntu Current Only)
  - Download Mainline Image, Headers, Modules
      $ cd ~/Downloads
      $ sudo dpkg -i *.deb
      $ update-initramfs
      $ update-grub
      $ sudo reboot

### ZFS Cleanup
  - Remove rpool and bpool mounted drives from being displayed

### Remove Snap

### Downloads

----

# Contributions
  - [Ubuntu](https://ubuntu.com/download/desktop)
  - [Mainline Kernels](https://kernel.ubuntu.com/~kernel-ppa/mainline/?C=N;O=D)
  - [Cubic](https://github.com/PJ-Singh-001/Cubic)
