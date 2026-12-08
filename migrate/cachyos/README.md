# Migrating the desktop to CachyOS

This folder turns the NixOS desktop config into something you can install on a
fresh CachyOS machine in one command. It was generated from:

- `nixos/modules/apps/*.nix`
- `nixos/modules/core.nix`
- `nixos/modules/desktop/*.nix`
- `nixos/modules/services/virtualisation.nix`
- `nixos/hosts/desktop/*.nix`

Package names were checked against the current Arch and CachyOS repositories and
the AUR.

## Quick start

### 1. Install CachyOS first

Use the CachyOS ISO with **Manual partitioning**, **Btrfs**, **Limine**, the
default `linux-cachyos` + LTS kernels, and select **"No Desktop"** on the
Desktop page. Keep **Base-devel + Common packages** selected. Do not pick the
Niri edition: this repo installs Niri, Noctalia and greetd itself, and your
dotfiles own the desktop config.

The full reasoning, partition sizes, filesystem and boot-manager comparison is
in [`POSTINSTALL.md`](POSTINSTALL.md), **Part 1 — Install CachyOS**.

### 2. Run CachyOS Hello once

On first boot, open `cachyos-hello`: update the system, leave Bluetooth and
Cachy Update on, keep Ananicy on (and use `game-performance`, not GameMode), and
skip the gaming/Winboat/VRAM/EAC buttons. Every button is explained in
[`POSTINSTALL.md`](POSTINSTALL.md), **Part 2 — CachyOS Hello**.

### 3. Run the installer

On the fresh CachyOS install, copy this folder over (or clone the repo), then:

```bash
cd migrate/cachyos
./install.sh
```

That is the one command. What it does:

1. Does a full `pacman -Syu` (partial upgrades are unsupported on Arch).
2. Installs everything in `packages-repo.txt` from the CachyOS/Arch repos in a
   single `pacman` transaction.
3. Installs everything in `packages-aur.txt` from the AUR with `paru` (or
   `yay`/`pikaur` if present; it bootstraps `paru-bin` if none exists).
4. Skips names missing from your enabled repos instead of aborting, and retries
   one-by-one if a batch fails, so one bad package cannot sink the run.

Options:

```bash
./install.sh --no-aur       # repo packages only, no AUR builds
./install.sh --no-upgrade   # skip the initial full upgrade
```

It is safe to re-run; everything uses `--needed`.

## Optional system setup

The package manager cannot do groups, services, sysctl or zram. This script
reproduces those parts of the NixOS config:

```bash
./system-setup.sh
```

Prefer to do it by hand, or want the full explanation of every step? Use
[`POSTINSTALL.md`](POSTINSTALL.md) instead: it is the verbose, manual version of
this script plus the parts the script deliberately leaves out.

It sets up: `docker`, `libvirtd`, `sshd`, `bluetooth`, `avahi`,
`ananicy-cpp`, `tailscaled`, `syncthing@<user>`, the user groups
(`docker`, `libvirt`, `i2c`, `video`, `render`, `input`), the `i2c-dev` module
for `ddcutil`, the `vm.*` / `net.*` sysctls, zram at 50% with zstd, and the
ALC1200A auto-mute workaround.

Power profiles stay on CachyOS's `power-profiles-daemon`; the NixOS
`tuned`/`tuned-ppd` pair is not installed because `tuned-ppd` conflicts with it.

## Not in one command (by design)

These are Nix-specific or need a decision, so they are manual:

- **NVIDIA driver** — CachyOS's `chwd` usually installs the open modules for the
  RTX 3090 during installation. Check with `nvidia-smi`; if it fails, run
  `sudo chwd -a`. If you install by hand, use `nvidia-open-dkms` (or the
  precompiled `linux-cachyos-nvidia-open`); the proprietary driver also works.
  Keep `nvidia-drm.modeset=1 fbdev=1` in the kernel cmdline.
  `nvidia-container-toolkit` is installed for Docker GPU passthrough
  (`devices: ["nvidia.com/gpu=all"]`). Full steps are in Part 3 §10.
- **greetd + Niri session** — packages are installed; write
  `/etc/greetd/config.toml`:

  ```toml
  [terminal]
  vt = 1

  [default_session]
  command = "tuigreet --time --remember --remember-session"
  user = "greeter"
  ```

  then `sudo systemctl enable --now greetd`. `tuigreet` picks up the Niri
  session from `/usr/share/wayland-sessions`.
- **NTFS mounts** — add to `/etc/fstab` (same UUIDs as before; `uid=1000` is
  your user, `gid=100` is `users`):

  ```fstab
  UUID=A810C8EA10C8C114  /mnt/external-storage  ntfs3  uid=1000,gid=100,umask=022,iocharset=utf8,nofail,x-systemd.automount,x-systemd.device-timeout=10s  0 0
  UUID=78E2938CE2934CEE  /mnt/cold-storage      ntfs3  uid=1000,gid=100,umask=022,iocharset=utf8,nofail,x-systemd.automount,x-systemd.device-timeout=10s  0 0
  ```

  Then `sudo systemctl daemon-reload && sudo mount -a`.
- **HomeLab** — it is plain Docker Compose. `cd nixos/HomeLab`, copy
  `.env.example` to `.env`, fill it, `docker compose up -d`.
- **Hermes Agent** — was a Nix flake, no Arch package. Install it from upstream
  (`NousResearch/hermes-agent`) and point it at `http://127.0.0.1:8000/v1`.
- **PhotoGIMP** — copy the upstream `.config/GIMP/3.0` overlay into
  `~/.config/GIMP/3.2` once (that is what `hosts/desktop/apps.nix` did).
- **spicetify** — `spicetify-cli` and `spotify` are installed, but theme and
  extension setup is manual: run `spicetify` after Spotify has started once.
- **Dotfiles** — they live in `~/dotfiles`, not here: clone that repo and run
  `stow`.
- **Firewall / SSH hardening** — NixOS set `PermitRootLogin no` and disabled
  password auth. On Arch, edit `/etc/ssh/sshd_config.d/` if you want the same.
- **CachyOS kernel, sched_ext, ananicy rules** — CachyOS already ships its own
  performance defaults. `scx-scheds`, `scx-tools` and `cachyos-ananicy-rules`
  are installed; enable the loader with
  `sudo systemctl enable --now scx_loader`, set `default_sched = "scx_lavd"` in
  `/etc/scx_loader/config.toml`, or switch at runtime with
  `sudo scxctl switch --sched lavd --mode auto`. Use this instead of the old
  hand-written systemd unit. Do not combine Ananicy with GameMode.

## Where the names changed

A few Nix package names differ from Arch:

| Nix package | CachyOS / Arch package |
| --- | --- |
| `adw-gtk3` | `adw-gtk-theme` |
| `p7zip` | `7zip` |
| `sushi` | `sushi` (was `gnome-sushi`) |
| `kdePackages.kdeconnect-kde` | `kdeconnect` |
| `vesktop` | `vesktop-bin` |
| `opencode` | `opencode` |
| `zen-browser` (flake) | `zen-browser-bin` |
| `noctalia` | `noctalia-shell` |
| `tldr` | `tealdeer` (provides `tldr`) |
| `nvtopPackages.full` | `nvtop` |
| `proton-ge-bin` | `proton-ge-custom-bin` |
| `gh` | `github-cli` |
| `gnumake` | `make` |
| `noto-fonts-color-emoji` | `noto-fonts-emoji` |
| `ntfs3g` | `ntfs-3g` |
| `qemu` | `qemu-desktop` |
| `onlyoffice-desktopeditors` | `onlyoffice-bin` |
| `logseq` | `logseq-desktop-bin` |
| `stremio-linux-shell` | `stremio-linux-shell` (AUR) |
| `hydralauncher` | `hydra-launcher-bin` |
| `nirimon` | `nirimon-bin` |
| `vicinae` | `vicinae-bin` |
| `ananicy-rules-cachyos` | `cachyos-ananicy-rules` |

## ThinkPad

`hosts/thinkpad/default.nix` imports only `core`, `session`, `integration`,
`cli`, and `gui`. For the ThinkPad, skip the gaming, creative, virtualisation
and NVIDIA packages. The simplest path is to run `install.sh`, then remove the
extras you do not want; the lists are grouped by comment so it is easy to edit.
