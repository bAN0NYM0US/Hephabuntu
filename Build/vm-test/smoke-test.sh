#!/usr/bin/env bash
# Runs INSIDE the installed Hephabuntu guest (over SSH from vm-test.sh, or
# from preseed late_command). Prints PASS/FAIL lines; exit code = failures.
# Expected env: EXPECTED_PRETTY="Hephabuntu 24"
set -uo pipefail
fails=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1 -- $3"; fails=$((fails+1)); fi; }

chk pretty-name   'grep -q "^PRETTY_NAME=\"${EXPECTED_PRETTY:-Hephabuntu}\"" /etc/os-release' "EXPECTED_PRETTY=${EXPECTED_PRETTY:-Hephabuntu}"
chk no-snapd      '! dpkg -s snapd >/dev/null 2>&1' "snapd still installed"
chk grub-timeout  'grep -q "^GRUB_TIMEOUT=0" /etc/default/grub' "GRUB_TIMEOUT not 0"
for pkg in curl openssh-server zsh gnome-tweaks; do
  chk "pkg:$pkg" "dpkg -s $pkg >/dev/null 2>&1" "$pkg not installed (see compatibility.tsv)"
done
# fastfetch binary, or the neofetch fallback wrapper where the release
# has no usable fastfetch build (18.04/20.04).
chk "pkg:fastfetch" 'dpkg -s fastfetch >/dev/null 2>&1 || command -v fastfetch >/dev/null 2>&1' "no fastfetch binary or neofetch fallback (see compatibility.tsv)"
chk "browser:firefox" 'dpkg -s firefox >/dev/null 2>&1 || dpkg -s firefox-esr >/dev/null 2>&1' "no firefox deb installed (see compatibility.tsv)"
chk ssh-enabled   'systemctl is-enabled ssh >/dev/null 2>&1 || systemctl is-enabled openssh-server >/dev/null 2>&1' "ssh not enabled"
chk docker        'command -v docker >/dev/null || dpkg -s docker-ce >/dev/null 2>&1 || dpkg -s docker.io >/dev/null 2>&1' "no docker engine"
chk compat-matrix 'test -s /opt/hephabuntu/compatibility.tsv' "no /opt/hephabuntu/compatibility.tsv"
[[ -f /opt/hephabuntu/compatibility.tsv ]] && cat /opt/hephabuntu/compatibility.tsv

echo "SMOKE-RESULT fails=$fails"
exit "$fails"
