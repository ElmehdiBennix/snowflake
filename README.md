# Snowflake

NixOS configuration for a desktop and a ThinkPad, plus the Docker Compose
HomeLab stack and its documentation.

```text
snowflake/
├── nixos/          # Flake-based NixOS configuration; linked to /etc/nixos
├── migrate/        # Export of the package set for non-NixOS (CachyOS) installs
└── Docs/           # Current guides plus archived session logs
```

Dotfiles live separately in `~/dotfiles`.

## NixOS

The live system configuration is `/etc/nixos`, symlinked to `nixos/`:

```text
/etc/nixos -> /home/rambeau/snowflake/nixos
```

Build or switch the desktop:

```bash
cd /etc/nixos
sudo nixos-rebuild switch --flake .#desktop
```

Build or switch the ThinkPad:

```bash
cd /etc/nixos
sudo nixos-rebuild switch --flake .#thinkpad
```

The ThinkPad still needs a real `hardware-configuration.nix` generated on that
machine before it can boot from this configuration.

## CachyOS migration

`migrate/cachyos/` exports the desktop package set to CachyOS/Arch names so a
fresh install can be set up in one command:

```bash
cd migrate/cachyos
./install.sh          # repo packages + AUR packages
./system-setup.sh     # optional: services, groups, sysctl, zram
```

See [`migrate/cachyos/README.md`](migrate/cachyos/README.md) for what is
installed and the Nix-to-Arch name mapping, and
[`migrate/cachyos/POSTINSTALL.md`](migrate/cachyos/POSTINSTALL.md) for the
verbose manual post-install guide plus a description of every package.

## HomeLab

`nixos/HomeLab/` is a plain Docker Compose stack, not NixOS OCI containers:

- Unsloth Studio and its OpenAI-compatible API
- ComfyUI
- n8n
- Native Hermes Agent, pointed at the Unsloth container

All data is under `/mnt/cold-storage/HomeLab`. All published ports bind to
`127.0.0.1`.

```bash
cd /etc/nixos/HomeLab
cp .env.example .env
$EDITOR .env
docker compose up -d
```

See [`nixos/HomeLab/README.md`](nixos/HomeLab/README.md) and
[`Docs/homelab-ai-stack.md`](Docs/homelab-ai-stack.md).

## Documentation

- [`nixos/README.md`](nixos/README.md) — NixOS tree, modules, and rebuild flow
- [`Docs/README.md`](Docs/README.md) — all current guides and the archive
- [`Docs/nixos-beginner-workflow.md`](Docs/nixos-beginner-workflow.md) — daily
  NixOS workflow, packages, updates, rollback
- [`Docs/storage-ntfs-shared.md`](Docs/storage-ntfs-shared.md) — NTFS mounts,
  Steam, and HomeLab data storage
- [`Docs/multi-machine-nixos.md`](Docs/multi-machine-nixos.md) — host split and
  adding another machine
