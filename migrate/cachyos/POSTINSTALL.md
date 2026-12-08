# CachyOS setup — install, Hello, and manual post-install

This file is the complete CachyOS setup guide for this desktop. It has three
parts:

- **Part 1 — Install CachyOS:** the decisions the live installer asks about.
- **Part 2 — CachyOS Hello:** what the first-boot welcome app does, and what to
  click on this machine.
- **Part 3 — Manual post-install:** the hand-run companion to
  `system-setup.sh`. Use it **instead of** the script if you want to see and
  understand every change.

Part 3 assumes:

- a fresh **CachyOS** install on the desktop (Ryzen + RTX 3090);
- your user is **`rambeau`** (change it if not);
- `./install.sh` already ran, so the packages exist;
- the session will be **Niri + greetd/tuigreet**, like the NixOS config;
- the sound card is the **Realtek ALC1200A** (the auto-mute workaround).

Run the parts in order. Every command is written out; nothing is hidden in a
script. If a step says “already done”, skip it. Part 1 happens on the live ISO,
Part 2 on the first boot, and Part 3 after `./install.sh`.

---

# Part 1 — Install CachyOS (initial setup)

Do this once, from the live ISO, before anything else. It covers the decisions
the installer asks about: edition, firmware mode, partitioning, filesystem,
boot manager, kernel, desktop packages and the user account.

CachyOS is an **online installer**: it downloads packages while installing, so
a stable, reasonably fast connection is required.

Sources: CachyOS wiki [installation guide](https://wiki.cachyos.org/installation/installation_on_root),
[filesystem](https://wiki.cachyos.org/installation/filesystem),
[boot managers](https://wiki.cachyos.org/installation/boot_managers),
[desktop environments](https://wiki.cachyos.org/installation/desktop_environments),
[post-install](https://wiki.cachyos.org/configuration/post_install_setup) and
[chwd](https://wiki.cachyos.org/features/chwd/chwd/).

## 1.1 Pick the edition and the desktop option

The installer's Desktop page is a package chooser. **"No Desktop" is a real,
supported choice**: it installs the base system and boots to a text console.

| Choice | What it installs | Use it here? |
| --- | --- | --- |
| **No Desktop** | base + CachyOS tooling + the `Base-devel + Common` groups; no compositor, no display manager | **Yes — recommended.** |
| **Niri** | only `cachyos-niri-noctalia` + `sddm` | No. It ships CachyOS's own Niri/Noctalia configuration and SDDM. You already have dotfiles and want greetd/tuigreet. |
| KDE, GNOME, Hyprland, etc. | a full desktop environment | No. Not needed for this migration. |

Why No Desktop is the right pick for this machine:

- your Niri config, Noctalia config, themes and keybinds live in `~/dotfiles`;
- your login flow is **greetd + tuigreet**, not SDDM;
- `install.sh` installs `niri`, `noctalia-shell`, `greetd`, `greetd-tuigreet`
  and the rest, so the Niri edition would duplicate and compete with them;
- it keeps the base small and predictable, which is the point of a one-command
  restore.

The Niri edition is not *wrong*, it is just a different starting point: it is
for someone who wants CachyOS's ready-made Niri desktop. Here, the desktop is
your dotfiles.

## 1.2 Requirements, USB and firmware

Minimum: 3 GB RAM, 30 GB disk, stable internet. Recommended: 8 GB RAM, 50 GB
SSD/NVMe, x86-64-v3 CPU. This desktop (Ryzen + RTX 3090) is well above both.

Prepare the USB:

1. Download the CachyOS desktop ISO and verify it against the checksum on the
   download page.
2. Write it with **Ventoy** (recommended: you can keep several ISOs and a copy of
   the CachyOS ISO for chroot recovery), balenaEtcher, Rufus or `dd`.
3. Keep a copy of the ISO on another drive. CachyOS's own docs recommend it for
   troubleshooting via `cachy-chroot`.

Firmware settings (UEFI install):

- **Disable Secure Boot** and **CSM** while installing. Secure Boot can be set up
  again later (the CachyOS Secure Boot page, or `eac-setup` from Hello).
- Set **Legacy USB Support** to **Auto**.
- Boot the USB in **UEFI** mode, not Legacy/BIOS.
- Sanity check from the live ISO:

```bash
efibootmgr -v
# must NOT print: EFI variables are not supported on this system.
```

If the installer only offers GRUB and Limine on the bootloader page, you booted
in Legacy mode and should reboot the USB in UEFI mode.

Some MSI boards violate the UEFI spec and misbehave with GRUB/rEFInd; Limine and
systemd-boot are the safe fallbacks there. This is not an MSI machine, but it is
worth knowing if the installer behaves oddly.

## 1.3 Partition manually

CachyOS's docs are explicit: **use Manual partitioning**. The "Install
alongside" and "Replace partition" options are not 100% reliable and can fail.
Manual partitioning also lets you leave the two NTFS data disks untouched — they
are mounted later by UUID in Part 3, §12.

Create two partitions on the system disk:

| Partition | Size | Filesystem | Mount point | Flags |
| --- | --- | --- | --- | --- |
| EFI / boot | see table below | FAT32 | `/boot` (GRUB: `/boot/efi`) | `boot` |
| Root | at least 20 GiB; use the rest of the disk | Btrfs (recommended) | `/` | — |

ESP size depends on the boot manager:

| Boot manager | Minimum ESP size | Mount point |
| --- | --- | --- |
| Limine | **4096 MiB** | `/boot` |
| systemd-boot | 2048 MiB | `/boot` |
| rEFInd | 2048 MiB | `/boot` |
| GRUB | 512 MiB | `/boot/efi` |

Do **not** create a swap partition. CachyOS's Calamares defaults to no swap and
uses **ZRAM** instead; Part 3 §4 verifies it. If you want hibernation later, that
is a separate decision and needs a real swap file/partition.

Filesystem choice (CachyOS wiki):

| Filesystem | Good for | Notes |
| --- | --- | --- |
| **Btrfs** | **default and recommended** | snapshots, transparent ZSTD compression (level 3 by default), grows/shrinks |
| XFS | simple and fast | cannot shrink |
| ext4 | simplest, most common | can shrink offline only |
| ZFS | advanced users | out-of-tree module, not compatible with RT kernels, heavy |
| F2FS | NAND/flash longevity | weaker fsck, cannot shrink |

Btrfs is the right choice here: it is the default, it gives you snapshots before
and after every `pacman` transaction (via Snapper + `snap-pac`), and the
installer creates a permanent "Fresh CachyOS Installation" snapshot you can roll
back to. Its default subvolume layout is:

| Subvolume | Mount |
| --- | --- |
| `@` | `/` |
| `@home` | `/home` |
| `@root` | `/root` |
| `@srv` | `/srv` |
| `@cache` | `/var/cache` |
| `@tmp` | `/var/tmp` |
| `@log` | `/var/log` |

Encryption is optional. If you enable LUKS, note that only GRUB can boot with an
encrypted `/boot`, and TRIM is blocked by dm-crypt by default. Part 3 does not
require encryption; add it only if you want it.

## 1.4 Choose the boot manager

CachyOS offers four. The installer auto-configures whichever you pick.

| Boot manager | Firmware | Btrfs snapshot menu | Notes |
| --- | --- | --- | --- |
| **Limine** | UEFI + BIOS | **yes**, `limine-snapper-sync` | current installer default; modern, themeable; `/boot` must be FAT |
| systemd-boot | UEFI only | no (custom setup only) | simplest, fastest, best MSI fallback; no snapshot rollback |
| GRUB | UEFI + BIOS | yes, `grub-btrfs-support` | choose it for encrypted `/boot` or widest filesystem support; slower |
| rEFInd | UEFI only | no | graphical multi-boot scanner; can have MSI quirks |

**Recommendation: Limine.** It is the current Calamares default, it supports both
firmware types, and on CachyOS it integrates Snapper snapshots into the boot menu
out of the box (`limine-snapper-sync`). That makes a broken update recoverable
from the boot menu, which is exactly what you want on a daily desktop.

If you pick **systemd-boot**, you lose the snapshot menu: snapshots still exist,
but you restore them from a live ISO/chroot. If you pick **GRUB**, install
`grub-btrfs-support` afterwards. If you dual-boot Windows, Limine finds it with
`limine-scan`; systemd-boot needs the Windows EFI binaries copied into its ESP.

## 1.5 Keep the default kernel

The installer preselected:

- `linux-cachyos` — the default CachyOS kernel: 1000 Hz tick, Clang ThinLTO,
  AutoFDO profile, BORE/EEVDF options, sched-ext support;
- `linux-cachyos-headers`;
- `linux-cachyos-lts` + headers — a stable fallback.

Keep both kernels. The LTS entry is your escape hatch if a kernel update breaks
something; it costs disk space, not performance.

Guidance from the CachyOS kernel docs:

- **`linux-cachyos`** is the recommended default. Use it unless you have a reason.
- Do not choose **BMQ** or **hardened** if you want sched-ext: BMQ does not
  support sched-ext and hardened is aggressively hardened at the cost of
  performance.
- **RT** kernels are for real-time audio/workloads, not for a general gaming
  desktop.
- You can add/remove kernels later with **CachyOS Kernel Manager**, which also
  builds custom variants and manages the sched-ext profile.

## 1.6 Desktop page, package page, user

1. **Desktop page:** select **No Desktop**.
2. **Packages page:** leave **Base-devel + Common packages** selected, with all
   its subgroups (Network, firewall, bluetooth, packages management, desktop
   integration, filesystem, fonts, audio, hardware, power, applications). This
   is the preselected, recommended set; deselecting pieces only creates work
   later. Leave **CachyOS Packages** and **CachyOS shell configuration**
   selected too.
3. **User page:** create your normal user (`rambeau`), add it to `wheel`, set a
   password, and do **not** enable autologin. CachyOS sets the login shell to
   **fish** by default; Part 3 §16 changes it to `zsh` to match NixOS.
4. **Summary page:** confirm the ESP, the root partition, the bootloader target
   and that there is no swap partition. Then install and reboot, removing the
   USB.

Don't install two desktop environments during the installer. If you later want a
second one, use CachyOS Settings/Shelly; the installer forbids selecting two.

## 1.7 What a "No Desktop" install already gives you

This is the part people underestimate. "No Desktop" is not a bare Arch install:
CachyOS still installs a large, opinionated base. Here is what you get before
`install.sh` runs.

| Area | Already installed / configured | Notes |
| --- | --- | --- |
| Kernel and boot | `linux-cachyos`, `linux-cachyos-lts`, headers, `mkinitcpio`, `amd-ucode` | two kernels; LTS is the fallback |
| CachyOS tooling | `cachyos-hello`, `cachyos-kernel-manager`, `cachyos-packageinstaller`, `cachyos-settings`, `cachyos-micro-settings`, `cachyos-wallpapers`, hooks, keyring, mirrorlists, `cachyos-rate-mirrors`, `chwd` | this is the CachyOS identity; do not remove it |
| Networking | `networkmanager`, `networkmanager-openvpn`, `iwd`, `wpa_supplicant`, `modemmanager`, `nss-mdns`, `dnsmasq`, `dnsutils`, `ethtool`, `usb_modeswitch`, `wireless-regdb`, `xl2tpd` | NetworkManager is enabled |
| Firewall | `ufw`, `ufw-extras` | **already enabled** with deny incoming / allow outgoing |
| Bluetooth | `bluez`, `bluez-utils`, `bluez-libs`, `bluez-obex`, `bluez-hid2hci` | `bluetooth.service` is enabled |
| Audio | `pipewire-pulse`, `pipewire-alsa`, `wireplumber`, `pavucontrol`, `alsa-utils`, `alsa-firmware`, `alsa-plugins`, `realtime-privileges` | full PipeWire stack, not just ALSA |
| Desktop plumbing | `xdg-utils`, `xdg-user-dirs`, `accountsservice`, `bash-completion`, `plocate`, `ffmpegthumbnailer`, GStreamer plugins, `vlc-plugins-all`, `poppler-glib`, `libdvdcss`, `libgsf`, `libopenraw` | GUI libraries and file helpers, even without a compositor |
| Fonts | `noto-fonts`, `noto-fonts-emoji`, `noto-fonts-cjk`, `ttf-meslo-nerd`, `ttf-dejavu`, `ttf-liberation`, `ttf-opensans`, `cantarell-fonts`, `awesome-terminal-fonts`, `ttf-bitstream-vera` | fonts are ready before the desktop |
| Filesystem and hardware | `btrfs-progs`, `xfsprogs`, `e2fsprogs`, `f2fs-tools`, `exfatprogs`, `nfs-utils`, `nilfs-utils`, `smartmontools`, `efitools`, `dmidecode`, `hdparm`, `hwinfo`, `mesa-utils`, `linux-firmware`, `sof-firmware`, `usbutils`, `lsscsi`, `sg3_utils`, `mtools` | plus the in-kernel `ntfs3` driver |
| Power | `power-profiles-daemon`, `upower`, `cpupower` | CachyOS uses PPD, not TuneD |
| CLI and tools | `git`, `btop`, `fastfetch`, `rsync`, `openssh`, `ripgrep`, `vim`, `nano`, `micro`, `alacritty`, `wget`, `duf`, `glances`, `meld`, `pv` | a usable text system immediately |
| Shells | `fish` (default login shell), `zsh`, CachyOS fish/zsh config | Part 3 §16 switches to zsh |
| Snapshots and maintenance | `cachyos-snapper-support` (`snapper` + `snap-pac`) on Btrfs, a fresh installation snapshot, `fstrim.timer`, `systemd-timesyncd`, `avahi-daemon`, `cups`, `arch-update.timer` | all enabled by the installer |
| Performance defaults | CachyOS sysctls (`70-cachyos-settings.conf`), ZRAM with `vm.swappiness=150`, udev I/O scheduler rules, NVIDIA/AMD module tweaks | see Part 3 §3 for the swappiness conflict |

Services the installer enables for you: **NetworkManager**, **cups**,
**avahi-daemon**, **systemd-timesyncd**, **Bluetooth**, **fstrim.timer**,
**arch-update.timer** (user) and **ufw**. Part 3 re-enables them anyway; the
commands are idempotent, so it is safe.

What it does **not** give you:

- no compositor, no display manager, no Niri/Noctalia, no greetd;
- no Docker, libvirt/QEMU, Syncthing, Tailscale;
- no Steam, MangoHud, GameMode, Proton;
- no creative apps (GIMP, Krita, OBS, DaVinci);
- no NTFS mounts for the two data disks;
- no dotfiles, no zsh login shell;
- no NVIDIA driver unless `chwd` matched your GPU during install (check below).

"No Desktop" still includes GUI libraries and GUI apps such as `alacritty` and
`pavucontrol`. It is a text-boot system, not a headless server.

## 1.8 First boot checklist

Log in on the text console and check the base before adding anything:

```bash
sudo pacman -Syu
systemctl --failed

# GPU: CachyOS runs chwd during install; this confirms the result
nvidia-smi
chwd --list-installed 2>/dev/null || true

# If nvidia-smi fails, let chwd detect and install the right profile, then reboot
sudo chwd -a

# networking and firmware basics
ip -br a
ping -c1 cachyos.org
zramctl
swapon --show
sudo ufw status
systemctl status fstrim.timer --no-pager
timedatectl
locale

# Btrfs only: the installer's fresh-install snapshot
snapper list 2>/dev/null || true
```

If `nvidia-smi` works, skip the driver work in Part 3 §10 except the Docker
container toolkit. If it does not, run `sudo chwd -a`, reboot, and re-check.

Then open **CachyOS Hello** (Part 2), and only after that run `./install.sh`.

---

# Part 2 — CachyOS Hello (after install)

CachyOS Hello (`cachyos-hello`, upstream `CachyOS/CachyOS-Welcome`) is the
GTK/Rust welcome app. It opens after the first graphical login, and you can run
it any time with:

```bash
cachyos-hello
```

Hello is a front-end for commands you could type yourself: it calls `pacman`,
`systemctl`, `cachyos-rate-mirrors`, `eac-setup` and similar. Nothing is hidden,
and every button has a CLI equivalent below.

## 2.1 The Utilities / Fixes page

| Button | What it actually does | Use it here? |
| --- | --- | --- |
| **Update System** | runs a full system update in a terminal (`pacman -Syu`) | **Yes**, first thing |
| **Remove Orphans** | `pacman -Rns` on every `pacman -Qtdq` result | Optional; safe, but read the list |
| **Rank Mirrors** | runs `cachyos-rate-mirrors` | Optional; do it if downloads are slow |
| **Install Gaming Packages** | installs `cachyos-gaming-meta` + `cachyos-gaming-applications` | **Skip**: `install.sh` installs your exact gaming list |
| **Install Winboat** | installs `winboat`, `docker`, `docker-compose` and enables `docker.socket` | Skip; Part 3 sets up Docker deliberately |
| **VRAM Management** | installs `dmemcg-booster` (and `plasma-foreground-booster` on KWin) | Hidden on NVIDIA; skip |
| **Setup EAC** | runs `eac-setup` (Secure Boot + EAC kernel); asks before enrolling keys | Only if a game needs Easy Anti-Cheat |
| **DNS Server** | changes/resets NetworkManager DNS; supports DNS-over-TLS and a local `blocky` proxy | Optional; leave it alone unless you want encrypted DNS |

The gaming button is convenient but broader than this migration:
`cachyos-gaming-meta` pulls `proton-cachyos-slr` and `umu-launcher`, and
`cachyos-gaming-applications` pulls Steam, Lutris, Heroic, Faugus, GameScope,
MangoHud and Goverlay. `install.sh` already installs the subset taken from the
NixOS config, so clicking it here mostly adds launchers you did not ask for.
Running both is harmless, just redundant.

## 2.2 The Tweaks page

Each checkbox is a systemd unit (system or user). Enabling a tweak installs its
package if needed.

| Tweak | Unit / package | What it does | Use it here? |
| --- | --- | --- | --- |
| **Profile-sync-daemon** | `psd.service` (user), `profile-sync-daemon` | moves browser profiles to tmpfs, fewer SSD writes | Optional |
| **Systemd-oomd** | `systemd-oomd.service` | userspace OOM killer | Leave off unless you actually hit OOM |
| **Bpftune** | `bpftune.service`, `bpftune-git` | eBPF auto-tuning of network sysctls | Leave off for predictability |
| **Bluetooth** | `bluetooth.service`, `bluez` | Bluetooth stack | **Yes** (already on from the installer) |
| **Ananicy Cpp** | `ananicy-cpp.service`, `ananicy-cpp` | auto-nice background processes | **Yes** — then use `game-performance`, not GameMode |
| **Cachy Update** | `arch-update.timer` (user), `cachy-update` | update notifier/tray | **Yes** (already on from the installer) |

**GameMode vs Ananicy C++:** CachyOS's gaming guide says not to combine them.
Both try to change process niceness and they fight. Pick one:

- **Recommended:** keep **Ananicy C++** and launch games with CachyOS's
  `game-performance` wrapper (it switches PPD and the scx scheduler profile, not
  niceness);
- **Alternative:** disable Ananicy C++ and keep **GameMode**
  (`gamemode %command%`).

This repo installs `gamemode`, and `system-setup.sh` enables `ananicy-cpp`, so the
recommended path is Ananicy + `game-performance`. If you prefer GameMode, disable
Ananicy (Part 3 §5 has the command) and do not use `game-performance`.

## 2.3 Recommended sequence for this desktop

1. **Update System** — get the freshly installed system current.
2. **Rank Mirrors** — only if the update was slow.
3. **Bluetooth** — confirm it is checked (it should already be).
4. **Cachy Update** — confirm it is checked (it should already be).
5. **Ananicy C++** — check it (recommended). Use `game-performance` in Steam.
6. Profile-sync-daemon — optional, only if you care about browser SSD writes.
7. Leave **Systemd-oomd** and **Bpftune** off unless you have a specific reason.
8. **Do not** click Install Gaming Packages, Winboat, VRAM Management or EAC.
9. Close Hello, then run `install.sh` and continue with Part 3.

## 2.4 CLI equivalents

| Hello action | Command |
| --- | --- |
| Update System | `sudo pacman -Syu` |
| Remove Orphans | `sudo pacman -Rns $(pacman -Qtdq)` (only if the list is non-empty) |
| Rank Mirrors | `sudo cachyos-rate-mirrors` |
| Install Gaming Packages | `sudo pacman -S cachyos-gaming-meta cachyos-gaming-applications` |
| Install Winboat | `sudo pacman -S winboat docker docker-compose && sudo systemctl enable --now docker.socket` |
| VRAM Management | `sudo pacman -S dmemcg-booster` (+ `plasma-foreground-booster` on KWin) |
| Setup EAC | `sudo eac-setup` |
| Profile-sync-daemon | `systemctl --user enable --now psd.service` |
| Systemd-oomd | `sudo systemctl enable --now systemd-oomd.service` |
| Bpftune | `sudo systemctl enable --now bpftune.service` |
| Bluetooth | `sudo systemctl enable --now bluetooth.service` |
| Ananicy C++ | `sudo systemctl enable --now ananicy-cpp.service` |
| Cachy Update | `systemctl --user enable --now arch-update.timer` |

---

# Part 3 — Manual post-install (sections 0–21)

This is the hand-run equivalent of `system-setup.sh`: groups, services, sysctls,
ZRAM, audio, NVIDIA, greetd, mounts and the user-level app setup. Run it after
Part 2 and after `./install.sh`.

## 0. Before you start

```bash
# full upgrade first — never install on a stale Arch database
sudo pacman -Syu

# check the CachyOS repo is enabled (you should see cachyos-* packages)
pacman -Sl cachyos | head

# make sure an AUR helper exists (installer bootstraps paru if needed)
command -v paru || command -v yay
```

If `pacman -Sl cachyos` prints nothing, fix `/etc/pacman.conf` first: CachyOS
ships `[cachyos]` and `[cachyos-v3]`/`[cachyos-extra-v3]` entries. Without them
`davinci-resolve`, `zen-browser-bin`, `onlyoffice-bin`, `vesktop-bin`,
`noctalia-shell`, `bibata-cursor-theme`, `protonplus` and
`cachyos-ananicy-rules` come from the AUR instead (slower).

---

## 0.1 Locale, time zone, hostname

The NixOS config set `Europe/Paris`, `en_US.UTF-8` with French `LC_*` extras,
and hostname `nixos-desktop`. Reproduce them:

```bash
sudo localectl set-locale LANG=en_US.UTF-8
sudo localectl set-keymap us
sudo timedatectl set-timezone Europe/Paris
sudo hostnamectl set-hostname cachyos-desktop

# French date/number formats for the LC_* variables
sudo tee /etc/locale.conf >/dev/null <<'EOF'
LANG=en_US.UTF-8
LC_ADDRESS=fr_FR.UTF-8
LC_IDENTIFICATION=fr_FR.UTF-8
LC_MEASUREMENT=fr_FR.UTF-8
LC_MONETARY=fr_FR.UTF-8
LC_NAME=fr_FR.UTF-8
LC_NUMERIC=fr_FR.UTF-8
LC_PAPER=fr_FR.UTF-8
LC_TELEPHONE=fr_FR.UTF-8
LC_TIME=fr_FR.UTF-8
EOF
```

Arch generates UTF-8 locales by default; `locale -a | grep -E 'en_US|fr_FR'`
confirms. The hostname is cosmetic — use whatever you prefer.

## 0.2 CPU microcode (AMD)

The NixOS config enabled `hardware.cpu.amd.updateMicrocode`. CachyOS ships
`amd-ucode` and the installer normally adds it to the initramfs. Verify:

```bash
pacman -Q amd-ucode
grep -q amd-ucode /boot/grub/grub.cfg 2>/dev/null && echo "GRUB: ok"
ls /boot/amd-ucode.img 2>/dev/null
```

If it is missing, `sudo pacman -S amd-ucode` and regenerate the boot entry
(`sudo grub-mkconfig -o /boot/grub/grub.cfg` or `sudo sdboot-manage gen`).

---

## 1. Groups

```bash
# ddcutil needs this group; it may not exist yet
sudo groupadd -f i2c

sudo usermod -aG docker,libvirt,i2c,video,render,input rambeau

# verify
id rambeau
```

What each membership buys you:

| Group | Why |
| --- | --- |
| `docker` | run containers without `sudo` (HomeLab stack) |
| `libvirt` | manage QEMU/KVM VMs in `virt-manager` |
| `i2c` | let `ddcutil` talk to monitor DDC/CI buses |
| `video` / `render` | GPU device access (games, VA-API, compute) |
| `input` | read `/dev/input/*` (some game/controller tooling) |

**Log out and back in** (or reboot) before these take effect. `newgrp` only fixes
one shell and hides mistakes.

---

## 2. i2c-dev module (monitor brightness / input control)

```bash
echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf
sudo modprobe i2c-dev

# verify: should list /dev/i2c-* nodes
ls /dev/i2c-*
```

`ddcutil` (used by Noctalia and monitor controls) cannot see monitors without
this module. The `modules-load.d` file makes it load on every boot.

---

## 3. Kernel sysctls

```bash
sudo tee /etc/sysctl.d/99-desktop.conf >/dev/null <<'EOF'
# From snowflake nixos/hosts/desktop/performance.nix
vm.vfs_cache_pressure = 50
vm.swappiness = 100
vm.max_map_count = 2147483642
net.core.default_qdisc = cake
net.ipv4.tcp_congestion_control = bbr
EOF

sudo sysctl --system

# verify
sysctl vm.swappiness net.ipv4.tcp_congestion_control net.core.default_qdisc
```

| Setting | Meaning |
| --- | --- |
| `vm.vfs_cache_pressure=50` | keep dentry/inode caches longer (desktop responsiveness) |
| `vm.swappiness=100` | with zram, swap early and cheaply instead of dropping cache |
| `vm.max_map_count=2147483642` | large value required by some games/Proton and AI runtimes |
| `default_qdisc=cake` | bufferbloat-friendly queueing for the network |
| `tcp_congestion_control=bbr` | higher-throughput TCP on lossy/long links |

`cake` requires `sch_cake` (built into the CachyOS kernel) and `bbr` requires
`tcp_bbr` (also built in). If a value refuses to apply, reboot and re-check.

### CachyOS overrides `vm.swappiness` when ZRAM starts

Do not be surprised if `sysctl vm.swappiness` says **150** after a reboot.
`cachyos-settings` ships `/usr/lib/udev/rules.d/30-zram.rules`, which raises
`vm.swappiness` to 150 when the ZRAM device is initialised, and disables zswap.
It runs after `sysctl --system`, so it wins. That value is intentional for
CachyOS's ZRAM setup.

If you want the NixOS value (100) to win, mask the udev assignment with a later
rule instead of editing the package file:

```bash
sudo tee /etc/udev/rules.d/99-zz-swappiness.rules >/dev/null <<'EOF'
ACTION=="add", SUBSYSTEM=="block", KERNEL=="zram0", ATTR{disksize}=="0", \
  RUN+="/sbin/sysctl -w vm.swappiness=100"
EOF
```

`/etc/udev/rules.d` sorts after `/usr/lib/udev/rules.d`, so this is the last
write. Reboot and verify with `sysctl vm.swappiness`. If you do not care, leave
CachyOS's 150 alone; it is tuned for the default ZRAM size.

Also note that `cachyos-settings` already provides the sysctls in
`/usr/lib/sysctl.d/70-cachyos-settings.conf` (`vm.swappiness`, `vm.vfs_cache_pressure`,
`vm.page-cluster`, `kernel.nmi_watchdog`, `net.core.netdev_max_backlog`, etc.).
The file above is additive and only overrides the values you care about.

---

## 4. zram swap

Check first — CachyOS may already have configured it:

```bash
zramctl
```

If `zramctl` prints a device, you are done; skip the rest of this section. If it
prints nothing:

```bash
sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
EOF

sudo systemctl daemon-reload
sudo systemctl start systemd-zram-setup@zram0.service

zramctl
swapon --show
```

zram gives you compressed RAM-backed swap (50% of RAM, zstd). The NixOS config
used the same size and algorithm. It is what makes `vm.swappiness=100` sensible.

---

## 5. systemd services

```bash
sudo systemctl enable --now docker.service
sudo systemctl enable --now libvirtd.service
sudo systemctl enable --now sshd.service
sudo systemctl enable --now bluetooth.service
sudo systemctl enable --now avahi-daemon.service
sudo systemctl start polkit.service      # D-Bus activated; start now, no enable
sudo systemctl start upower.service      # D-Bus activated; start now, no enable
sudo systemctl enable --now fstrim.timer
sudo systemctl enable --now ananicy-cpp.service
sudo systemctl enable --now tailscaled.service
sudo systemctl enable --now syncthing@rambeau.service

# AMD virtualisation module used by libvirt/KVM
echo kvm_amd | sudo tee /etc/modules-load.d/kvm-amd.conf
sudo modprobe kvm_amd

systemctl --failed
```

| Service | Why |
| --- | --- |
| `docker` | HomeLab Compose stack and the GPU containers |
| `libvirtd` | QEMU/KVM backend for `virt-manager` |
| `sshd` | remote login, as on NixOS (key-only after §13) |
| `bluetooth` | `bluetui` and Bluetooth audio/peripherals |
| `avahi-daemon` | mDNS so KDE Connect / NAS / printers are discovered |
| `polkit` | authorization daemon used by GParted, package tools, etc. |
| `upower` | battery/AC state for Noctalia's power widget |
| `fstrim.timer` | weekly SSD TRIM (`services.fstrim.enable`) |
| `ananicy-cpp` | auto-nice background work with CachyOS rules |
| `tailscaled` | Tailscale mesh VPN |
| `syncthing@rambeau` | file sync as your user |

If a unit is “missing”, its package did not install; re-run `./install.sh`.
Syncthing's web UI is at `http://127.0.0.1:8384` (see §15).

**Already done by the CachyOS installer:** NetworkManager, `cups`,
`avahi-daemon`, `systemd-timesyncd`, `bluetooth`, `fstrim.timer`,
`arch-update.timer` and `ufw` are enabled during installation. Re-enabling them
here is harmless (`enable --now` is idempotent); the only genuinely new units are
Docker, libvirt and Syncthing/Tailscale.

**GameMode vs Ananicy C++:** this enables `ananicy-cpp`, and the package list
also installs `gamemode`. CachyOS's gaming guide says not to combine them: both
change process niceness and they conflict. Choose one:

```bash
# Recommended: keep Ananicy, do not use gamemode; launch games with:
#   game-performance %command%

# Alternative: keep GameMode, drop Ananicy
sudo systemctl disable --now ananicy-cpp.service
```

`game-performance` is CachyOS's wrapper: it switches power-profiles-daemon to
`performance` and asks `scx_loader` for the scheduler's Gaming profile, then
restores both when the game exits. It does not touch niceness, so it coexists
with Ananicy.

### mDNS name resolution

`avahi` only advertises; resolving `.local` names also needs `nss-mdns` wired
into NSS (NixOS did this with `nssmdns4 = true`):

```bash
grep '^hosts:' /etc/nsswitch.conf
# expected: hosts: mymachines mdns_minimal [NOTFOUND=return] resolve [!UNAVAIL=return] files myhostname dns
```

If `mdns_minimal` is absent, edit the `hosts:` line to include
`mdns_minimal [NOTFOUND=return]` before `files`. This is what makes
`nas.local`-style names work in Nautilus/KDE Connect.

---

## 6. sched_ext CPU scheduler (scx_lavd)

CachyOS ships `scx_loader` (package `scx-tools`) as the supported way to run
sched_ext schedulers. `scx-scheds` provides the schedulers themselves. The NixOS
config hand-wrote a `scx-lavd` unit for the same job; on CachyOS use the loader:

```bash
# scx-tools is in packages-repo.txt; this is a no-op if already installed
sudo pacman -S --needed scx-tools scx-scheds

# create the preferred config from the package template
sudo mkdir -p /etc/scx_loader
sudo cp /usr/share/scx_loader/config.toml /etc/scx_loader/config.toml
```

Set the default scheduler and mode in `/etc/scx_loader/config.toml`:

```toml
# CachyOS uses the "scx_" prefix in the loader config
default_sched = "scx_lavd"
default_mode = "Auto"
```

Then enable it:

```bash
sudo systemctl enable --now scx_loader.service
systemctl status scx_loader --no-pager

# verify: the active scheduler name should be visible here
cat /sys/kernel/sched_ext/root/ops 2>/dev/null || true

# runtime switching (scxctl is part of scx-tools)
sudo scxctl switch --sched lavd --mode auto
sudo scxctl restore        # back to the config default
```

`scx_loader` looks for its config in this order:
`/etc/scx_loader/config.toml` (preferred), `/etc/scx_loader.toml`,
`/usr/share/scx_loader/config.toml`, `/usr/share/scx_loader.toml`. The CachyOS
Kernel Manager writes `/etc/scx_loader.toml`; both work, but do not keep two
different defaults in two files.

Power-profiles-daemon on CachyOS is patched to switch the scx profile when you
change power mode, and `game-performance` switches it to `Gaming` while a game
runs. That is why `default_mode = "Auto"` is a good default.

If `scx_loader` is not present in your CachyOS version, use the binary directly
with a small unit (this is exactly what the NixOS module did):

```bash
sudo tee /etc/systemd/system/scx-lavd.service >/dev/null <<'EOF'
[Unit]
Description=scx_lavd sched_ext CPU scheduler
After=systemd-modules-load.service

[Service]
Type=simple
ExecStart=/usr/bin/scx_lavd
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now scx-lavd.service
```

Do not run both. Pick one.

---

## 7. Power profiles

CachyOS uses **power-profiles-daemon**, not `tuned`:

```bash
systemctl status power-profiles-daemon --no-pager
powerprofilesctl get
powerprofilesctl set balanced
```

Do **not** install `tuned-ppd`: it conflicts with PPD. This is why the package
list dropped the NixOS `tuned`/`tuned-ppd` pair. Noctalia and UPower read PPD, so
the power mode widget keeps working.

---

## 8. ALC1200A audio auto-mute workaround

The Realtek ALC1200A reports the front headphone jack as plugged and auto-mute
then silences the rear Line Out. Recreate the NixOS unit:

```bash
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
```

Verify after a reboot:

```bash
amixer -c Generic sget 'Auto-Mute Mode'
```

If your card is not called `Generic`, change `-c Generic` to `-c 0` or the right
card index from `aplay -l`.

---

## 9. Bluetooth

```bash
bluetoothctl power on
bluetoothctl scan on
# pair/trust with: bluetoothctl pair <MAC> ; bluetoothctl trust <MAC>
```

`bluetui` gives the same thing as a TUI.

---

## 10. NVIDIA driver and Docker GPU passthrough

CachyOS' installer runs **`chwd`** (CachyOS Hardware Detection) and normally
installs the right driver. Check first:

```bash
nvidia-smi
chwd --list-installed 2>/dev/null || true
```

If it works, skip to the container-toolkit part below. If not, let `chwd` detect
and install the matching profile, then reboot:

```bash
sudo chwd -a
# or inspect the choices first
chwd --list-all
```

On an RTX 3090 (Ampere), the profile is normally the **open** kernel module
(`nvidia-open-dkms`). CachyOS also ships precompiled modules per kernel
(`linux-cachyos-nvidia-open`, `linux-cachyos-lts-nvidia-open`, etc.), so you do
not need DKMS unless you build a custom kernel. A manual fallback is:

```bash
sudo pacman -S linux-cachyos-headers nvidia-open-dkms \
  nvidia-utils lib32-nvidia-utils nvidia-settings
```

Wayland needs `nvidia_drm.modeset=1` (and `nvidia_drm.fbdev=1` for the
framebuffer console). Add them the CachyOS way for your boot manager:

- **Limine (current installer default):** add
  `nvidia_drm.modeset=1 nvidia_drm.fbdev=1` to `KERNEL_CMDLINE[default]` in
  `/etc/default/limine`, then `sudo limine-mkinitcpio`.
- **systemd-boot:** edit `LINUX_OPTIONS=` in `/etc/sdboot-manage.conf`, then
  `sudo sdboot-manage gen`.
- **GRUB:** add them to `GRUB_CMDLINE_LINUX_DEFAULT` in `/etc/default/grub`,
  then `sudo grub-mkconfig -o /boot/grub/grub.cfg`.
- **rEFInd:** edit the "Boot using default options" line in
  `/boot/refind_linux.conf`; no regeneration needed.

Optional but recommended for early KMS: put
`nvidia nvidia_modeset nvidia_uvm nvidia_drm` in `MODULES` in
`/etc/mkinitcpio.conf`, then `sudo limine-mkinitcpio` (Limine) or
`sudo mkinitcpio -P` (other boot managers).

Reboot, then verify:

```bash
nvidia-smi
cat /proc/cmdline        # should contain nvidia_drm.modeset=1
```

Docker GPU passthrough (the HomeLab Unsloth container uses
`devices: ["nvidia.com/gpu=all"]`):

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker

# smoke test with any CUDA image
docker run --rm --gpus all nvidia/cuda:12.6.3-base-ubuntu24.04 nvidia-smi
```

---

## 11. greetd + Niri session

Niri and `greetd-tuigreet` are installed. Configure the greeter:

```bash
sudo tee /etc/greetd/config.toml >/dev/null <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --remember-session --sessions /usr/share/wayland-sessions"
user = "greeter"
EOF

# the greeter user is created by the greetd package; check it exists
getent passwd greeter

sudo systemctl enable --now greetd.service
```

If another display manager is enabled (GDM, SDDM, LightDM), disable it:
`sudo systemctl disable --now gdm.service` (or the matching unit).

The Niri session file comes from the `niri` package:
`/usr/share/wayland-sessions/niri.desktop`. Your actual Niri config lives in the
dotfiles repo (`~/.config/niri/config.kdl`) — see §16.

### Session environment variables

NixOS set these in `environment.sessionVariables` (`desktop/session.nix`,
`hardware/nvidia.nix`). Recreate them for your user:

```bash
mkdir -p ~/.config/environment.d
tee ~/.config/environment.d/10-desktop.conf >/dev/null <<'EOF'
QT_QPA_PLATFORM=wayland
QT_QPA_PLATFORMTHEME=qt5ct
QT_WAYLAND_DISABLE_WINDOWDECORATION=1
GTK_THEME=adw-gtk3-dark
XCURSOR_THEME=Bibata-Modern-Ice
XCURSOR_SIZE=24
# NVIDIA-only; the driver normally sets these itself. Uncomment only if a
# GL/GBM app misbehaves on the proprietary driver.
#GBM_BACKEND=nvidia-drm
#__GLX_VENDOR_LIBRARY_NAME=nvidia
EOF
```

`environment.d` is read by the systemd user session, which greetd starts. A
reboot (or a fresh login) applies it. Niri can also set variables inline with an
`environment { ... }` block in `config.kdl`; do one or the other, not both.

### Keyboard layout

The NixOS config set `layout = "us"` for X11. For the Wayland session, put it in
Niri's config (`~/.config/niri/config.kdl`):

```kdl
input {
    keyboard {
        xkb {
            layout "us"
        }
    }
}
```

§0.1 already set the X11/console layout with `localectl`.

### XDG user directories

NixOS ran `xdg-user-dirs-update` as a systemd user unit. Niri does not run XDG
autostart entries, so either run it once or spawn it at startup:

```bash
xdg-user-dirs-update
```

or add to `~/.config/niri/config.kdl`:

```kdl
spawn-at-startup "xdg-user-dirs-update"
```

This creates `~/Desktop`, `~/Downloads`, `~/Documents`, etc.

---

## 12. NTFS storage mounts

The UUIDs are the same as on NixOS (they belong to the disks, not the OS).
Create the mount points and add the entries:

```bash
sudo mkdir -p /mnt/external-storage /mnt/cold-storage

sudo tee -a /etc/fstab >/dev/null <<'EOF'

# Shared NTFS storage (in-kernel ntfs3), from nixos/hosts/desktop/storage.nix
UUID=A810C8EA10C8C114  /mnt/external-storage  ntfs3  uid=1000,gid=100,umask=022,iocharset=utf8,nofail,x-systemd.automount,x-systemd.device-timeout=10s  0 0
UUID=78E2938CE2934CEE  /mnt/cold-storage      ntfs3  uid=1000,gid=100,umask=022,iocharset=utf8,nofail,x-systemd.automount,x-systemd.device-timeout=10s  0 0
EOF

sudo systemctl daemon-reload
sudo mount -a
df -h /mnt/external-storage /mnt/cold-storage
```

Why those options:

- `ntfs3` — kernel driver, faster and safer than the old FUSE `ntfs-3g`; parity
  with `boot.supportedFilesystems = [ "ntfs" ]`.
- `uid=1000,gid=100` — files owned by `rambeau`/`users` (your UID/GID on Arch).
- `umask=022` — normal read/write, no group/other write.
- `nofail` + `x-systemd.automount` — boot does not block if a disk is unplugged;
  it mounts on first access, exactly like the NixOS config.

HomeLab data directories (equivalent of the `systemd.tmpfiles.rules`):

```bash
sudo mkdir -p \
  /mnt/cold-storage/HomeLab/unsloth/{workspace,studio,host,huggingface} \
  /mnt/cold-storage/HomeLab/comfyui/{models,input,output,user,custom_nodes,custom_venv}
```

Ownership comes from the NTFS mount (`uid=1000,gid=100`), so do not `chown` them.

---

## 13. Firewall and SSH hardening

NixOS enabled a firewall and key-only SSH. CachyOS already installs `ufw` and
enables it with **deny incoming / allow outgoing** during installation, so you
only need to open the ports this desktop uses:

```bash
sudo pacman -S --needed ufw     # already installed on a normal CachyOS install

sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp                 # sshd
sudo ufw allow 5353/udp               # avahi/mDNS
sudo ufw allow 1714:1764/tcp          # kdeconnect
sudo ufw allow 1714:1764/udp          # kdeconnect
sudo ufw allow 22000/tcp              # syncthing
sudo ufw allow 22000/udp              # syncthing QUIC
sudo ufw allow 21027/udp              # syncthing discovery
sudo ufw enable
sudo systemctl enable --now ufw
sudo ufw status verbose
```

If you use Tailscale, its interface is already trusted by ufw; if not, add
`sudo ufw allow in on tailscale0`.

SSH hardening (same values as `nixos/modules/core.nix`):

```bash
sudo tee /etc/ssh/sshd_config.d/10-hardening.conf >/dev/null <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
EOF

# validate before restarting, so you do not lock yourself out
sudo sshd -t && sudo systemctl restart sshd
```

Make sure your public key is in `~/.ssh/authorized_keys` **before** disabling
password auth.

---

## 14. Tailscale

```bash
sudo tailscale up
tailscale status

# optional: SSH over Tailscale, independent of sshd
sudo tailscale set --ssh
```

---

## 15. Syncthing

```bash
systemctl status syncthing@rambeau --no-pager
```

Open `http://127.0.0.1:8384` (or tunnel it over Tailscale), set a GUI
username/password, then re-add the folders you synced on NixOS. Arch defaults:

- config: `~/.config/syncthing`
- data: `~/.local/state/syncthing`

NixOS used `~/.local/share/syncthing` for data. If you want the old database,
move it into the Arch data dir **while Syncthing is stopped**.

---

## 16. Dotfiles and shell

Dotfiles are a separate repo (`~/dotfiles`):

```bash
git clone <your-dotfiles-remote> ~/dotfiles
cd ~/dotfiles
stow <package>          # repeat for the packages you use
```

Set Zsh as the login shell:

```bash
chsh -s /usr/bin/zsh
```

Restore at least `~/.config/niri/config.kdl`, `~/.config/zsh`, `~/.config/ghostty`,
`~/.config/nvim`, `~/.config/tmux`, and your SSH keys. The NixOS config only
managed the packages; the session itself was always your dotfiles.

---

## 17. Spotify + Spicetify

```bash
# launch Spotify once so it creates its preferences
spotify &
sleep 5

spicetify backup apply
spicetify config extensions "adblockify.js|hidePodcasts.js|keyboardShortcut.js|shuffle.js"
spicetify apply
```

These four extensions are the ones the NixOS `programs.spicetify` block enabled.
Then open Spotify and log in. There is no in-app installer: the patched app is
read-only, so future extension changes are `spicetify config ... && spicetify apply`.

---

## 18. PhotoGIMP

```bash
git clone --depth 1 https://github.com/Diolinux/PhotoGIMP /tmp/photogimp
mkdir -p ~/.config/GIMP/3.2
cp -a /tmp/photogimp/.config/GIMP/3.0/. ~/.config/GIMP/3.2/
```

Do this **once** and before opening GIMP, so you do not overwrite your own
changes later. This replaces the NixOS activation script that seeded the config
and wrote a marker file.

---

## 19. Hermes Agent

Hermes was a Nix flake (`NousResearch/hermes-agent`) with no Arch package.
Install it from upstream, then reproduce the settings from
`nixos/hosts/desktop/hermes.nix`:

| Setting | Value |
| --- | --- |
| model provider | `custom` |
| base URL | `http://127.0.0.1:8000/v1` (the Unsloth container) |
| API key env | `UNSLOTH_STUDIO_AUTH_TOKEN` |
| toolsets | `all` |
| backend | dashboard on `127.0.0.1:9119` |
| `SOUL.md` | “You are a helpful local AI operator. Prefer local tools and never expose credentials.” |

Store the token outside the repo, e.g. `/var/lib/hermes/unsloth.env`:

```bash
sudo install -d -m 0700 /var/lib/hermes
sudo tee /var/lib/hermes/unsloth.env >/dev/null <<'EOF'
UNSLOTH_STUDIO_AUTH_TOKEN=replace-me
EOF
sudo chmod 600 /var/lib/hermes/unsloth.env
```

If you run Hermes as a systemd unit, make it start after Docker
(`After=docker.service`, `Wants=docker.service`) and point
`EnvironmentFile=` at that file, like the NixOS module did.

---

## 20. HomeLab stack

The HomeLab is plain Docker Compose, not NixOS OCI containers:

```bash
cd /path/to/snowflake/nixos/HomeLab
cp .env.example .env
$EDITOR .env

docker compose up -d
docker compose ps
docker compose logs -f unsloth   # first start downloads models
```

All ports bind to `127.0.0.1`, as documented.

---

## 21. Final verification checklist

```bash
systemctl --failed
groups
zramctl
swapon --show
sysctl vm.swappiness net.ipv4.tcp_congestion_control
nvidia-smi
docker run --rm hello-world
docker run --rm --gpus all nvidia/cuda:12.6.3-base-ubuntu24.04 nvidia-smi
tailscale status
systemctl status syncthing@rambeau --no-pager
df -h /mnt/external-storage /mnt/cold-storage
```

Then log out and confirm the greetd → Niri session starts, Noctalia appears, the
monitors respond to brightness keys (`ddcutil`), audio plays to the rear Line
Out, and Bluetooth devices connect.

---

# Package reference

Everything below is installed by `./install.sh`. “Why” points back to the NixOS
module that needed it.

## CLI, development, DevOps

From `nixos/modules/apps/cli.nix` unless noted.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `bat` | `cat` with syntax highlighting and Git integration | readable config/log viewing in the terminal |
| `btop` | CPU/RAM/GPU/disk/network monitor (TUI) | quick system overview, replaces heavy GUI monitors |
| `eza` | modern `ls` with icons, Git status, tree view | daily directory listings |
| `fastfetch` | system-info fetch at shell start | cosmetic, same role as on NixOS |
| `fzf` | fuzzy finder for files, history, commands | powers shell pickers and `tmux`/editor workflows |
| `gdu` | parallel disk-usage analyzer (TUI) | find what is filling disks (useful with the NTFS drives) |
| `git` | version control | AUR builds, dotfiles, this repo |
| `github-cli` | `gh` — GitHub from the terminal | auth for `gh-dash`, PR/issue work |
| `jq` | JSON processor | scripts and API debugging |
| `make` | build automation | base-devel-style builds (AUR, Packer) |
| `neovim` | terminal text editor | the editor in the terminal workflow |
| `rclone` | sync/backup to cloud and remote storage | backups and remote copies |
| `stow` | symlink farm manager for dotfiles | installs `~/dotfiles` cleanly |
| `tealdeer` | `tldr` client with community examples | fast command examples (NixOS used `tldr`) |
| `tmux` | terminal multiplexer | persistent sessions, remote work |
| `tesseract` | OCR engine | text extraction from screenshots/images |
| `yazi` | terminal file manager with previews | fast file browsing |
| `zoxide` | smarter `cd` using frecency | navigation |
| `lazydocker` | Docker TUI | logs, containers, images for the HomeLab |
| `lazygit` | Git TUI | commit/branch work |
| `nvtop` | GPU process monitor (NVIDIA/AMD/Intel) | watch the RTX 3090 under games/AI (NixOS used `nvtopPackages.full`) |
| `sops` | secrets editor with encryption | editing encrypted config/secrets |
| `age` | modern file encryption | `sops` backend |
| `packer` | HashiCorp image builder | builds the Vagrant boxes referenced in recent commits |

## Devices and archives

From `nixos/modules/apps/cli.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `android-tools` | `adb`, `fastboot`, etc. | Android device work |
| `openssl` | TLS/crypto CLI and libraries | certificates, debugging, scripts |
| `scrcpy` | mirror and control Android over USB/Wi-Fi | phone on the desktop |
| `sshfs` | mount a remote directory over SSH | remote files without syncing |
| `7zip` | 7z/zip/rar-capable archiver | replaces the removed `p7zip` package |
| `unrar` | RAR extractor | archives from other people |
| `unzip` | ZIP extractor | downloads, releases |
| `zip` | ZIP creator | packaging files |

## Shell

From `nixos/modules/core.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `zsh` | interactive shell | `programs.zsh.enable`, login shell |

## Wayland and desktop

From `nixos/modules/desktop/session.nix`, `core.nix`, and `apps/gui.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `adw-gtk-theme` | libadwaita-looking GTK3 theme (formerly `adw-gtk3`) | `GTK_THEME=adw-gtk3-dark` |
| `alsa-utils` | `amixer`, `aplay`, `alsactl` | the ALC1200A auto-mute unit runs `amixer` |
| `awww` | animated wallpaper daemon for Wayland | background on Niri (`awww`/swww fork) |
| `bibata-cursor-theme` | Bibata cursor set | `XCURSOR_THEME=Bibata-Modern-Ice` |
| `bluetui` | Bluetooth manager TUI | `hardware.bluetooth` without a heavy GUI |
| `ddcutil` | DDC/CI monitor control | brightness/input via the `i2c` group |
| `easyeffects` | PipeWire audio effects and EQ | system-wide audio processing |
| `ghostty` | GPU-accelerated terminal | the terminal in the Niri session |
| `gnome-themes-extra` | Adwaita-dark and extra GTK themes | theme completeness for GTK apps |
| `niri` | scrollable-tiling Wayland compositor | `programs.niri.enable` |
| `noctalia-shell` | Quickshell desktop shell (bar, launcher, control center) | NixOS had `noctalia` |
| `noto-fonts-emoji` | color emoji font | emoji rendering (NixOS had `noto-fonts-color-emoji`) |
| `nwg-look` | GTK settings editor for Wayland | theme/cursor/font tuning |
| `papirus-icon-theme` | Papirus icon theme | desktop icon theme |
| `pipewire` | media server for audio/video | `services.pipewire` |
| `pipewire-alsa` | ALSA compatibility for PipeWire | 32-bit/ALSA apps keep working |
| `pipewire-pulse` | PulseAudio compatibility for PipeWire | `pulse.enable = true` |
| `qpwgraph` | PipeWire graph patchbay | route audio between apps/devices |
| `qt5ct` | Qt5 style/config tool | `qt.platformTheme = "qt5ct"` |
| `qt5-wayland` | Qt5 Wayland platform plugin | Qt5 apps render natively on Niri |
| `qt6ct` | Qt6 style/config tool | Qt6 theming |
| `qt6-wayland` | Qt6 Wayland platform plugin | Qt6 apps render natively on Niri |
| `rtkit` | real-time scheduling broker | `security.rtkit` for low-latency audio |
| `udiskie` | removable-drive automounter | USB sticks/disks mount automatically |
| `wiremix` | PipeWire mixer TUI | per-app volume without a GUI |
| `wireplumber` | PipeWire session/policy manager | required for PipeWire to behave |
| `wl-clipboard` | `wl-copy`/`wl-paste` | clipboard in Wayland scripts |
| `xdg-desktop-portal` | portal host | file pickers/screen share plumbing |
| `xdg-desktop-portal-gnome` | GNOME portal backend | screencast support under Niri |
| `xdg-desktop-portal-gtk` | GTK portal backend | file chooser for GTK apps |
| `xwayland-satellite` | rootless XWayland for Niri | X11-only apps (games, some tools) |
| `greetd` | minimal login manager | replaces GDM/SDDM |
| `greetd-tuigreet` | text greeter for greetd | the login screen on the console |

## Media, documents, notes

From `nixos/modules/apps/gui.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `foliate` | e-book reader | EPUB reading |
| `mpv` | video player | local playback (NixOS used `mpv-with-scripts`) |
| `swayimg` | image viewer for Wayland | quick image viewing |
| `zathura` | PDF viewer | documents |
| `file-roller` | archive manager GUI | open archives from Nautilus |
| `ffmpegthumbnailer` | video thumbnails | previews in Nautilus |
| `gparted` | partition editor | disk work, paired with `ntfs-3g` |
| `kdeconnect` | phone/desktop integration | notifications, file transfer, clipboard |
| `keepassxc` | password manager | credentials |
| `nautilus` | GNOME file manager | `services.gvfs` integration |
| `ntfs-3g` | NTFS userspace tools (`mkntfs`, `ntfsfix`) | create/repair NTFS from GParted |
| `onlyoffice-bin` | OnlyOffice desktop editors | office documents |
| `sushi` | GNOME file previewer | Nautilus quick preview (NixOS `sushi`) |
| `vesktop-bin` | Discord client with Vencord | chat (NixOS `vesktop`) |
| `xdg-user-dirs` | creates Desktop/Downloads/Documents/... | `xdg-user-dirs` systemd unit in NixOS |
| `zed` | GPU code editor | editing outside the terminal (NixOS `zed-editor`) |
| `zen-browser-bin` | Zen Browser | `zen-browser` flake on NixOS |

## Creative

From `nixos/modules/apps/creative.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `davinci-resolve` | professional video editor/color grader | video work (unfree) |
| `ffmpeg` | audio/video converter and libraries | transcoding, thumbnails, scripts |
| `gimp` | image editor | 3.2.x, matching the PhotoGIMP config |
| `obs-studio` | screen recording/streaming | capture and streaming |

## Gaming

From `nixos/modules/apps/gaming.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `steam` | Steam client + runtime | `programs.steam` (multilib) |
| `gamemode` | on-demand performance mode | `programs.gamemode` (governor, renice) |
| `gamescope` | micro-compositor (FSR, frame limit) | `steam.gamescopeSession` |
| `goverlay` | MangoHud configuration GUI | tune the overlay |
| `mangohud` | FPS/frametime/GPU overlay | performance monitoring in games |
| `protonplus` | Proton/Wine version manager | manage Proton-GE builds |
| `protontricks` | winetricks for Proton prefixes | fix game-specific issues |
| `sunshine` | game/desktop streaming host | remote play to another screen |

## Desktop integration and network

From `nixos/modules/desktop/integration.nix`, `core.nix`, `session.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `avahi` | mDNS/DNS-SD daemon | discover NAS, printers, KDE Connect |
| `bluez` | Bluetooth stack and `bluetoothctl` | `hardware.bluetooth` (includes bluez-utils) |
| `dbus-broker` | faster D-Bus message broker | NixOS had it; CachyOS usually ships it already |
| `dconf` | GNOME/GTK settings backend | `programs.dconf.enable` |
| `gvfs` | virtual filesystem for Nautilus | Trash, Network, mounts |
| `gvfs-mtp` | MTP backend | Android phone storage in Nautilus |
| `gvfs-nfs` | NFS backend | NFS shares |
| `gvfs-smb` | SMB/CIFS backend | Windows/NAS shares |
| `gnome-keyring` | secret storage daemon | app passwords, keyring |
| `modemmanager` | mobile broadband control | WWAN modems |
| `networkmanager` | network management daemon | `networking.networkmanager` |
| `nss-mdns` | NSS module for `.local` mDNS resolution | `nssmdns4 = true` in `desktop/integration.nix` |
| `polkit` | privilege authorization daemon | `security.polkit` |
| `syncthing` | continuous file sync | `services.syncthing` |
| `tailscale` | WireGuard mesh VPN client | `services.tailscale` |
| `udisks2` | disk/partition D-Bus service | `services.udisks2`, GParted/Nautilus mounts |
| `ufw` | iptables/nftables front-end firewall | CachyOS enables it by default; kept here for parity and other bases |
| `upower` | battery/AC/power daemon | `services.upower` |
| `xdg-utils` | `xdg-open` and friends | open links/files from apps |

## Virtualisation

From `nixos/modules/services/virtualisation.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `docker` | container runtime | `virtualisation.docker`, HomeLab |
| `docker-compose` | Compose plugin/binary | the HomeLab `compose.yaml` |
| `libvirt` | VM management daemon/API | `virtualisation.libvirtd` |
| `qemu-desktop` | QEMU/KVM emulator | VM backend |
| `virt-manager` | VM GUI | `programs.virt-manager` |
| `edk2-ovmf` | UEFI firmware for VMs | UEFI guests |
| `swtpm` | software TPM | Windows 11 guests |
| `dnsmasq` | DHCP/DNS for libvirt networks | default NAT network |
| `nvidia-container-toolkit` | GPU access for containers | HomeLab GPU passthrough |

## Performance and power

From `nixos/hosts/desktop/performance.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `ananicy-cpp` | auto-nice daemon | `services.ananicy` |
| `cachyos-ananicy-rules` | CachyOS auto-nice ruleset | NixOS used `ananicy-rules-cachyos` |
| `scx-scheds` | sched_ext schedulers (`scx_lavd`, ...) | the NixOS `scx-lavd` unit |
| `scx-tools` | `scx_loader` DBus service and `scxctl` client | supported runtime switching for the sched_ext scheduler |
| `zram-generator` | systemd zram swap generator | `zramSwap` (zstd, 50%) |

## Fonts and graphics stack

From `nixos/modules/core.nix` and `hardware/nvidia.nix`.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `ttf-jetbrains-mono` | JetBrains Mono font | `fonts.packages` |
| `ttf-jetbrains-mono-nerd` | Nerd Font patched variant | icons in terminal/prompt |
| `vulkan-icd-loader` | Vulkan loader | `hardware.graphics.enable` |
| `lib32-vulkan-icd-loader` | 32-bit Vulkan loader | Steam/Proton (32-bit games) |
| `vulkan-tools` | `vulkaninfo`, `vkcube` | verify the GPU/driver |

## Other apps

| Package | What it is | Why it is here |
| --- | --- | --- |
| `opencode` | terminal AI coding agent | `apps/cli.nix` |

## AUR packages

Installed by `paru`/`yay`; they build locally.

| Package | What it is | Why it is here |
| --- | --- | --- |
| `colloid-icon-theme` | Colloid icon theme | `colloid-icon-theme` in `gui.nix` |
| `gh-dash` | TUI dashboard for GitHub PRs/issues | `apps/cli.nix` |
| `speedtest-go` | Go speedtest CLI | `apps/cli.nix` (repo package is `speedtest-cli`) |
| `bottles` | Wine prefix manager (Flatpak-style GUI) | `apps/gui.nix` |
| `hydra-launcher-bin` | Hydra game launcher | `apps/gaming.nix` (`hydralauncher`) |
| `logseq-desktop-bin` | Logseq notes app | `apps/gui.nix` (`logseq`) |
| `nirimon-bin` | Niri monitor/output configuration TUI | `apps/gui.nix` (`nirimon`) |
| `nirius` | Niri workspace/output CLI | `apps/gui.nix` |
| `stremio-linux-shell` | Stremio streaming client (new shell) | `apps/gui.nix` |
| `vicinae-bin` | Raycast-style launcher for Wayland | `apps/gui.nix` (`vicinae`) |
| `spotify` | official Spotify client | needed by Spicetify |
| `spicetify-cli` | patches Spotify themes/extensions | `programs.spicetify` |
| `proton-ge-custom-bin` | Proton-GE builds | `steam.extraCompatPackages` |
| `vagrant` | VM lifecycle tool | `apps/cli.nix` |

---

## Notes and deliberate differences

- **`tuned` / `tuned-ppd` are not installed.** CachyOS uses
  `power-profiles-daemon`; `tuned-ppd` conflicts with it.
- **`gnome-sushi` is called `sushi`** on Arch; **`p7zip` is now `7zip`**;
  **`adw-gtk3` is now `adw-gtk-theme`**; **`gh` is `github-cli`**.
- **`vesktop` is `vesktop-bin`**, **`hydralauncher` is `hydra-launcher-bin`**,
  **`nirimon` is `nirimon-bin`**, **`vicinae` is `vicinae-bin`**.
- **`zen-browser`, `noctalia`, `onlyoffice`, `davinci-resolve`, `protonplus`,
  `bibata-cursor-theme` and `cachyos-ananicy-rules`** come from the CachyOS
  repo. If that repo is disabled they are available from the AUR (see the
  commented fallbacks in `packages-aur.txt`).
- **`spotify-launcher`** is the repo alternative if you do not want the AUR
  package, but Spicetify works more predictably with the AUR `spotify` client.
