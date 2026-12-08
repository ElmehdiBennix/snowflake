# NixOS beginner workflow

This guide explains how this machine is managed. It assumes you are coming from
Arch Linux and are used to `pacman`, `yay`, and editable service files under
`/usr` or `/etc`.

---

## The one NixOS rule

> Permanent configuration belongs in `/etc/nixos`; temporary testing belongs in
> `nix shell` or `nix run`.

Do not install permanent packages with `nix-env`. Do not edit files in
`/nix/store`. If a change should survive a reboot, it goes in this repository.

---

## Where the configuration lives

The live configuration is a symlink:

```text
/etc/nixos -> /home/rambeau/snowflake/nixos
```

So editing `~/snowflake/nixos/...` edits the live configuration immediately.
The flake root is:

```text
/etc/nixos/flake.nix
/etc/nixos/flake.lock
```

There is no `configuration.nix`. The desktop entry point is
`/etc/nixos/hosts/desktop/default.nix`; it imports the rest.

The ThinkPad entry point is `/etc/nixos/hosts/thinkpad/default.nix`.

---

## Daily loop

```bash
cd /etc/nixos

# 1. Edit a module or host file.

# 2. Build without touching the running system.
sudo nixos-rebuild build --flake .#desktop

# 3. Activate.
sudo nixos-rebuild switch --flake .#desktop
```

Use `.#thinkpad` on the laptop.

`build` is the cheap safety check: it evaluates the whole configuration and
builds the system closure, but does not change the bootloader or running
services. If `build` succeeds, `switch` is very likely to succeed.

To try a configuration until the next reboot:

```bash
sudo nixos-rebuild test --flake .#desktop
```

To make it the default boot entry without activating it now:

```bash
sudo nixos-rebuild boot --flake .#desktop
```

---

## Permanent packages

Add packages to the module that describes where they belong:

| Kind of package | File |
| --- | --- |
| Shell, development, DevOps | `modules/apps/cli.nix` |
| Graphical desktop apps, themes | `modules/apps/gui.nix` |
| Steam, gamemode, overlays, streaming | `modules/apps/gaming.nix` |
| DaVinci Resolve, GIMP, OBS, ffmpeg | `modules/apps/creative.nix` |
| Shared system tools | `modules/core.nix` |
| One-machine-only package | `hosts/<name>/default.nix` |

Example — add a CLI tool:

```nix
# modules/apps/cli.nix
environment.systemPackages = with pkgs; [
  ripgrep
  fd
];
```

Example — add a desktop-only application:

```nix
# hosts/desktop/apps.nix or modules/apps/gui.nix
environment.systemPackages = with pkgs; [
  inkscape
];
```

Then rebuild. The package appears in `/run/current-system/sw/bin` and in your
shell after the new generation is active.

Do not add the same package to several modules. Nix deduplicates the store
paths, but duplicated declarations make the config harder to reason about.

---

## Temporary packages

For a one-off tool, do not edit the config:

```bash
nix shell nixpkgs#ripgrep
nix run nixpkgs#jq -- --version
nix build nixpkgs#hello
```

These use the flake registry and disappear when the shell exits. If you find
yourself using the same temporary tool every day, move it into a module.

---

## Updating

Update every flake input:

```bash
cd /etc/nixos
nix flake update
```

Update one input only:

```bash
nix flake update nixpkgs
nix flake update hermes-agent
```

Review the lock diff, then build:

```bash
git diff -- flake.lock
sudo nixos-rebuild build --flake .#desktop
sudo nixos-rebuild switch --flake .#desktop
```

`flake.lock` must be committed with the source change. An uncommitted lock file
is ignored by Nix when the flake is evaluated from a dirty Git tree in some
commands, which produces confusing “why is it still the old version?” results.

### Pinned non-flake inputs

PhotoGIMP is a non-flake input pinned to a commit:

```nix
photogimp = {
  url = "github:Diolinux/PhotoGIMP/fc61a8f...";
  flake = false;
};
```

After changing that URL, run:

```bash
nix flake lock
```

---

## Rollback

List generations:

```bash
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

Switch to the previous generation:

```bash
sudo nixos-rebuild switch --rollback
```

Test the previous generation until the next reboot:

```bash
sudo nixos-rebuild test --rollback
```

Rollback changes the running system and the default boot entry. It does not
delete files you created outside the Nix store.

---

## Reboots

A rebuild does not load a new kernel, NVIDIA driver, or some boot-time
settings. Reboot after changing:

- `boot.kernelPackages`, kernel modules, or kernel parameters
- NVIDIA drivers or `hardware.nvidia.*`
- `hardware.nvidia-container-toolkit.enable`
- firmware
- early boot / initrd settings
- filesystem or swap configuration

For ordinary packages and user services, `switch` is enough.

Check the running kernel:

```bash
uname -r
```

Check the kernel the current generation expects:

```bash
readlink -f /run/current-system/kernel
```

---

## Channels

This machine uses flakes. Do not run `nix-channel --add` or rely on
`nixos-` channels. Package versions come from `flake.lock`.

The old `nixpkgs-stable` input and stable fallback package were removed. If you
need an older package temporarily, use a pinned `nix shell` or add a dedicated
input deliberately; do not reintroduce a second channel by habit.

---

## Services

There are two kinds of services on this machine.

### Native systemd services

Examples: NetworkManager, PipeWire, greetd, Syncthing, Tailscale, OpenSSH,
Docker, libvirt, and Hermes Agent.

```bash
systemctl status hermes-agent
sudo systemctl restart hermes-agent
journalctl -u hermes-agent -f
```

A NixOS service is declared in a module, for example:

```nix
services.syncthing = {
  enable = true;
  user = "rambeau";
};
```

Do not edit unit files in `/etc/systemd/system`; they will be replaced.

### HomeLab Docker Compose services

Unsloth Studio, ComfyUI, and n8n are **not** NixOS services. They are plain
Docker Compose containers:

```bash
cd /etc/nixos/HomeLab
docker compose ps
docker compose logs -f
docker compose up -d
docker compose down
```

NixOS only enables Docker, the NVIDIA CDI toolkit, and the data directories. A
`nixos-rebuild switch` does not start or update these containers.

See [`homelab-ai-stack.md`](homelab-ai-stack.md).

---

## Secrets

Never put secrets in Nix files. Nix store paths are world-readable.

Current secret locations:

| Secret | Location |
| --- | --- |
| Compose passwords and n8n key | `/etc/nixos/HomeLab/.env` (gitignored, mode 600) |
| Hermes Unsloth API key | `/var/lib/hermes/unsloth.env` |
| Shell/OpenCode Unsloth key | `~/.config/unsloth/env` |

The Hermes unit loads its file with:

```nix
serviceConfig.EnvironmentFile = [ "-/var/lib/hermes/unsloth.env" ];
```

The leading `-` lets the unit start before the file exists. Hermes requests
fail until a valid key is written.

For a new secret, prefer a runtime file or a secret manager over
`environment.systemPackages` or `environment.variables`.

---

## Inspecting options

Use the official option search first:

- <https://search.nixos.org/options>
- <https://search.nixos.org/packages>

For local inspection:

```bash
nixos-option services.openssh
nixos-option hardware.nvidia
```

If `nixos-option` is unavailable, evaluate the option directly:

```bash
nix eval --raw .#nixosConfigurations.desktop.config.networking.hostName
```

---

## Garbage collection

The shared module enables weekly garbage collection and keeps 14 days of
history:

```nix
nix.gc = {
  automatic = true;
  dates = "weekly";
  options = "--delete-older-than 14d";
};
```

Manual cleanup:

```bash
sudo nix-collect-garbage --delete-older-than 14d
```

Deleting old generations removes your rollback targets. Keep at least the last
known-good generation.

---

## Common problems

### “Path ... is not tracked by Git”

Flakes only see files tracked by Git. For a new file, either commit it or mark
it intent-to-add:

```bash
git add -N nixos/hosts/desktop/new-file.nix
```

Then rebuild.

### Evaluation error in a module

Read the first error, not the last stack frame. Common causes:

- a missing `;`
- an option that does not exist in this nixpkgs version
- a package renamed or removed
- importing a desktop-only module on the ThinkPad

Check the option on <https://search.nixos.org/options> before guessing.

### Build succeeds, switch fails

Usually a runtime conflict: a port in use, a mount that cannot be activated, or
a service that fails to start. The switch output names the failing unit.

```bash
systemctl --failed
journalctl -xe
```

### NVIDIA or Docker GPU stopped working

Reboot after changing NVIDIA or `hardware.nvidia-container-toolkit.enable`,
then:

```bash
nvidia-smi
docker run --rm --device nvidia.com/gpu=all \
  nvidia/cuda:12.9.1-base-ubuntu24.04 nvidia-smi
```

### Cold storage is missing

The mounts use `nofail`, so boot still succeeds. HomeLab containers may fail
until the drive is back. Reconnect it, then:

```bash
ls /mnt/cold-storage/HomeLab
cd /etc/nixos/HomeLab && docker compose up -d
```

### You need the old generation at boot

At the systemd-boot menu, choose an older NixOS generation. After booting it,
make it permanent with:

```bash
sudo /run/current-system/bin/switch-to-configuration boot
```

---

## Safety checklist

- Edit files under `~/snowflake/nixos`, not `/nix/store`.
- Run `nixos-rebuild build` before `switch` when the change is non-trivial.
- Commit `flake.lock` with `flake.nix`.
- Keep hardware scans machine-specific.
- Do not put secrets in Nix files.
- Reboot after kernel, NVIDIA, or Docker GPU changes.
- Keep a known-good generation for rollback.
- Stop Compose before unmounting cold storage.
