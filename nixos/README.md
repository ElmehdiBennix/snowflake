# NixOS configuration

This directory is the complete NixOS configuration for both machines. It is
stowed as `/etc/nixos`:

```text
/etc/nixos -> /home/rambeau/snowflake/nixos
```

## Tree

```text
nixos/
├── flake.nix                  # Inputs and desktop/ThinkPad outputs
├── flake.lock                 # Pinned nixpkgs, Zen, Hermes, Spicetify, PhotoGIMP
├── HomeLab/                   # Plain Docker Compose stack (see its README)
│   ├── compose.yaml
│   ├── .env.example
│   ├── .gitignore
│   └── README.md
├── hosts/
│   ├── desktop/
│   │   ├── default.nix        # Desktop import map and identity
│   │   ├── hardware-configuration.nix
│   │   ├── storage.nix        # NTFS mounts and HomeLab directories
│   │   ├── performance.nix    # zram, sysctls, ananicy, scx, tuned, i2c
│   │   ├── audio.nix          # ALC1200A auto-mute workaround
│   │   ├── apps.nix           # Zen, Spicetify, PhotoGIMP seed
│   │   └── hermes.nix         # Native Hermes -> Unsloth container
│   └── thinkpad/
│       ├── default.nix
│       └── hardware-configuration.nix   # Placeholder until scanned
└── modules/
    ├── core.nix               # Users, locale, Nix, SSH, PipeWire, fonts
    ├── desktop/
    │   ├── session.nix        # greetd, Niri, Wayland, Qt/GTK, input
    │   └── integration.nix    # GVFS, udisks2, Avahi, Tailscale, Syncthing
    ├── apps/
    │   ├── cli.nix            # Shell, development, DevOps tools
    │   ├── gui.nix            # Desktop applications and theming
    │   ├── gaming.nix         # Steam, gamemode, MangoHud, Sunshine
    │   └── creative.nix       # DaVinci Resolve, GIMP, OBS, ffmpeg
    ├── services/
    │   └── virtualisation.nix # Docker, libvirt, virt-manager
    └── hardware/
        ├── amd-cpu.nix        # AMD microcode
        └── nvidia.nix         # NVIDIA driver + Docker CDI toolkit
```

Only desktop machines import the desktop-only host files, gaming packages,
creative apps, and the NVIDIA module.

## Build and switch

```bash
cd /etc/nixos

# Evaluate and build without activating.
sudo nixos-rebuild build --flake .#desktop

# Activate.
sudo nixos-rebuild switch --flake .#desktop
```

Use `.#thinkpad` on the laptop. Before switching the ThinkPad, replace
`hosts/thinkpad/hardware-configuration.nix` with the output of:

```bash
sudo nixos-generate-config --show-hardware-config
```

## Updating

```bash
cd /etc/nixos
nix flake update
sudo nixos-rebuild build --flake .#desktop
sudo nixos-rebuild switch --flake .#desktop
```

To update one input:

```bash
nix flake update nixpkgs
```

The PhotoGIMP input is pinned by commit and is not a flake. Bump the URL in
`flake.nix`, then run `nix flake lock`.

## HomeLab services

`HomeLab/compose.yaml` is normal Docker Compose. NixOS provides Docker, the
NVIDIA CDI toolkit, and the `/mnt/cold-storage/HomeLab` directories; it
does not declare OCI containers.

```bash
cd /etc/nixos/HomeLab
docker compose up -d
docker compose ps
```

See [`HomeLab/README.md`](HomeLab/README.md) and
[`../Docs/homelab-ai-stack.md`](../Docs/homelab-ai-stack.md).

## Storage

The desktop imports `hosts/desktop/storage.nix`:

- `/mnt/external-storage` — 1.8 TB USB SSD for the shared Steam library
- `/mnt/cold-storage` — 1 TB HDD for bulk data and all HomeLab data

Both use the in-kernel `ntfs3` driver with `nofail` and automount. See
[`../Docs/storage-ntfs-shared.md`](../Docs/storage-ntfs-shared.md).

## Adding a machine

1. Create `hosts/<name>/default.nix`.
2. Generate `hosts/<name>/hardware-configuration.nix` on that machine.
3. Import `modules/core.nix`, plus `modules/desktop/*` and `modules/apps/*` if it
   has a graphical session.
4. Import only the CPU/GPU modules that apply.
5. Add `nixosConfigurations.<name>` to `flake.nix`.
6. Build before switching:

   ```bash
   nix build .#nixosConfigurations.<name>.config.system.build.toplevel
   ```

## Why this layout

- One flake lock pins every machine.
- Shared settings do not get duplicated between hosts.
- Hardware scans stay machine-specific.
- Desktop-only modules cannot leak into the ThinkPad.
- Rollback generations remain available with
  `sudo nixos-rebuild switch --rollback`.
