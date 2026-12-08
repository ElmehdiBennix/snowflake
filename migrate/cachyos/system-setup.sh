#!/usr/bin/env bash
# system-setup.sh - optional: reproduce the system-level (non-package) parts of
# the NixOS config on CachyOS. Run after install.sh.
#
# Does: groups, systemd services, sysctl tuning, zram config, i2c-dev module,
# and the ALC1200A auto-mute workaround. All steps are idempotent and each one
# only runs when it makes sense on this machine.
#
# Not handled here (see POSTINSTALL.md): greetd session, NTFS mounts in
# /etc/fstab, NVIDIA drivers, Hermes Agent, PhotoGIMP, spicetify themes.
set -euo pipefail

user="${SUDO_USER:-$USER}"
if [[ $user == root ]]; then
  echo "Run this as your normal user; it calls sudo when needed." >&2
  exit 1
fi

step() { printf '\n==> %s\n' "$*"; }

step "Groups for $user"
sudo groupadd -f i2c
for g in docker libvirt i2c video render input; do
  if getent group "$g" >/dev/null; then
    sudo usermod -aG "$g" "$user" && echo "  + $g"
  fi
done

step "i2c-dev (ddcutil monitor control)"
echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf >/dev/null
sudo modprobe i2c-dev

step "sysctl tuning"
sudo tee /etc/sysctl.d/99-desktop.conf >/dev/null <<'EOF'
# From snowflake nixos/hosts/desktop/performance.nix
vm.vfs_cache_pressure = 50
vm.swappiness = 100
vm.max_map_count = 2147483642
net.core.default_qdisc = cake
net.ipv4.tcp_congestion_control = bbr
EOF
sudo sysctl --system >/dev/null

step "zram (zstd, 50% of RAM)"
if [[ ! -e /etc/systemd/zram-generator.conf ]] && \
   ! grep -rqs '^\[zram' /usr/lib/systemd/zram-generator.conf 2>/dev/null; then
  sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
EOF
  sudo systemctl daemon-reload
  sudo systemctl restart systemd-zram-setup@zram0.service || true
  echo "  wrote /etc/systemd/zram-generator.conf"
else
  echo "  zram already configured; leaving it alone"
fi

step "Services"
enable_unit() {
  if systemctl list-unit-files "$1" 2>/dev/null | grep -q "$1"; then
    sudo systemctl enable --now "$1" >/dev/null 2>&1 \
      && echo "  on: $1" || echo "  could not start: $1"
  else
    echo "  missing unit (package not installed?): $1"
  fi
}
enable_unit docker.service
enable_unit libvirtd.service
enable_unit sshd.service
enable_unit bluetooth.service
enable_unit avahi-daemon.service
enable_unit ananicy-cpp.service
enable_unit tailscaled.service
enable_unit "syncthing@${user}.service"

step "ALC1200A auto-mute workaround"
if aplay -l 2>/dev/null | grep -qi 'Generic'; then
  sudo tee /etc/systemd/system/alsa-disable-automute.service >/dev/null <<'EOF'
[Unit]
Description=Disable HDA auto-mute so the rear Line Out stays active
After=sound.target
Wants=sound.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/bin/amixer -c Generic sset 'Auto-Mute Mode' Disabled

[Install]
WantedBy=sound.target
EOF
  sudo systemctl daemon-reload
  sudo systemctl enable --now alsa-disable-automute.service
  echo "  enabled alsa-disable-automute.service"
else
  echo "  no 'Generic' sound card found; skipping"
fi

cat <<'EOF'

==> Done. Notes:
  * Group changes apply after you log out and back in.
  * Power profiles: CachyOS uses power-profiles-daemon (not tuned). Nothing to
    do unless you previously installed tuned-ppd, which conflicts with it.
  * GameMode vs Ananicy: this script enables ananicy-cpp. Use
    `game-performance %command%` in Steam, not gamemode, or disable ananicy.
  * scx_lavd: sudo systemctl enable --now scx_loader, then set
    default_sched = "scx_lavd" in /etc/scx_loader/config.toml.
EOF
