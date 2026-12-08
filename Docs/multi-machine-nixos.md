# Multi-machine NixOS layout

The repository contains one reusable NixOS subtree:

```text
snowflake/nixos/
```

It is stowed directly as `/etc/nixos`:

```text
/etc/nixos -> /home/rambeau/snowflake/nixos
```

Only `nixos/` is linked into `/etc`. Do not link the whole repository: docs and
dotfiles do not belong in `/etc/nixos`.

Verify:

```bash
readlink -f /etc/nixos
ls /etc/nixos/flake.nix
```

Expected:

```text
/home/rambeau/snowflake/nixos
```

---

## Directory structure

```text
nixos/
├── flake.nix
├── flake.lock
├── README.md
├── HomeLab/              # Plain Docker Compose, not NixOS containers
├── hosts/
│   ├── desktop/
│   └── thinkpad/
└── modules/
    ├── core.nix
    ├── desktop/
    ├── apps/
    ├── services/
    └── hardware/
```

### `hosts/`

One directory per physical machine:

- `hosts/desktop/` — AMD Ryzen + NVIDIA RTX 3090
- `hosts/thinkpad/` — laptop host, hardware scan still pending

A host directory contains only machine identity and machine-specific choices:

- `default.nix` — host name, bootloader, import map
- `hardware-configuration.nix` — disks, UUIDs, kernel modules
- extra host files where useful, such as the desktop's `storage.nix`,
  `performance.nix`, `audio.nix`, `apps.nix`, and `hermes.nix`

A host file should not duplicate shared locale, audio, desktop-session, or user
settings. Those belong in `modules/`.

### `modules/`

Reusable cross-machine configuration:

| Path | Purpose |
| --- | --- |
| `core.nix` | users, locale, networking, Nix settings, SSH, PipeWire, fonts |
| `desktop/session.nix` | greetd, Niri, Wayland, Qt/GTK, keyboard |
| `desktop/integration.nix` | GVFS, udisks2, Avahi, Tailscale, Syncthing |
| `apps/cli.nix` | shell, development, DevOps, device, archive tools |
| `apps/gui.nix` | graphical apps, themes, media, files |
| `apps/gaming.nix` | Steam, gamemode, MangoHud, Sunshine |
| `apps/creative.nix` | DaVinci Resolve, GIMP, OBS, ffmpeg |
| `services/virtualisation.nix` | Docker, libvirt, virt-manager |
| `hardware/amd-cpu.nix` | AMD microcode |
| `hardware/nvidia.nix` | NVIDIA driver and Docker GPU runtime |

A module should answer: “what capability should machines that import this
get?”

### `hardware-configuration.nix`

Generated files stay inside each host directory. They contain:

- root Btrfs subvolumes
- EFI partition
- swap devices
- kernel modules
- I/O bus modules
- platform name

Never copy desktop UUIDs into the ThinkPad. Disk UUIDs are machine-specific.

---

## Desktop host

Build/switch:

```bash
cd /etc/nixos
sudo nixos-rebuild switch --flake .#desktop
```

The desktop imports:

```nix
./hardware-configuration.nix
./storage.nix
./performance.nix
./audio.nix
./apps.nix
./hermes.nix

../../modules/core.nix
../../modules/desktop/session.nix
../../modules/desktop/integration.nix
../../modules/apps/cli.nix
../../modules/apps/gui.nix
../../modules/apps/gaming.nix
../../modules/apps/creative.nix
../../modules/services/virtualisation.nix
../../modules/hardware/amd-cpu.nix
../../modules/hardware/nvidia.nix
```

Desktop-only pieces:

- NTFS mounts and HomeLab data directories
- zram, sysctls, ananicy, scx_lavd, tuned, i2c
- Realtek ALC1200A auto-mute workaround
- Zen Browser, Spicetify, PhotoGIMP
- Native Hermes Agent
- Docker Compose stack in `HomeLab/`

The ThinkPad does not import any of these.

---

## ThinkPad host

Build/switch after the hardware scan exists:

```bash
cd /etc/nixos
sudo nixos-rebuild switch --flake .#thinkpad
```

The placeholder `hardware-configuration.nix` has no root filesystem
definition. That is intentional: it prevents the wrong disk UUID or partition
layout from being copied from the desktop.

On the ThinkPad:

```bash
sudo nixos-generate-config --show-hardware-config
```

Or, from the installer:

```bash
sudo nixos-generate-config --root /mnt
cp /mnt/etc/nixos/hardware-configuration.nix \
  ./hosts/thinkpad/hardware-configuration.nix
```

Then add the CPU/GPU modules that apply:

- Intel CPU: `hardware.cpu.intel.updateMicrocode = true`
- AMD CPU: import `modules/hardware/amd-cpu.nix`
- Intel iGPU: Mesa only; do not import `modules/hardware/nvidia.nix`
- NVIDIA laptop GPU: import `modules/hardware/nvidia.nix` and configure
  Optimus/PRIME if present

---

## Shared and host-specific packages

Put a package in `modules/` only if it should exist on every machine that
imports that module.

- Shared CLI tools: `modules/apps/cli.nix`
- Desktop GUI tools: `modules/apps/gui.nix`
- Gaming: `modules/apps/gaming.nix`
- Creative apps: `modules/apps/creative.nix`
- Laptop-only tools: `hosts/thinkpad/default.nix`

This keeps the laptop from receiving Steam, DaVinci Resolve, or the NVIDIA
stack it does not need.

---

## HomeLab services

`HomeLab/` is intentionally outside `modules/`. It is a plain Docker Compose
stack managed with `docker compose`, not `virtualisation.oci-containers`.
NixOS only provides:

- Docker and the NVIDIA CDI toolkit
- the Compose CLI
- `/mnt/cold-storage/HomeLab` directories

See [`homelab-ai-stack.md`](homelab-ai-stack.md).

---

## Adding a third machine

1. Create `hosts/<machine>/default.nix`.
2. Generate `hosts/<machine>/hardware-configuration.nix`.
3. Import `modules/core.nix`, plus the desktop/app modules it needs.
4. Import only the CPU/GPU modules that apply.
5. Add `nixosConfigurations.<machine>` to `flake.nix`.
6. Build first:

   ```bash
   nix build .#nixosConfigurations.<machine>.config.system.build.toplevel
   ```

7. Switch after a successful build:

   ```bash
   sudo nixos-rebuild switch --flake .#<machine>
   ```

---

## Updating and rollback

Update all flake inputs:

```bash
cd /etc/nixos
nix flake update
sudo nixos-rebuild switch --flake .#desktop
```

Update one input:

```bash
nix flake update nixpkgs
```

Build without activating:

```bash
sudo nixos-rebuild build --flake /etc/nixos#desktop
```

Roll back:

```bash
sudo nixos-rebuild switch --rollback
```

Roll back temporarily until the next reboot:

```bash
sudo nixos-rebuild test --rollback
```

---

## Safety checklist

- Keep hardware scans machine-specific.
- Keep GPU modules machine-specific.
- Keep shared account/time/audio/locale settings in `modules/core.nix`.
- Keep the desktop shell in `modules/desktop/session.nix`.
- Keep HomeLab services in Compose, not Nix OCI containers.
- Never link the whole Snowflake repository to `/etc/nixos`.
- Build a host before switching it.
- Commit and lock the flake before major updates.
