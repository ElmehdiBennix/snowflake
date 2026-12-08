# HomeLab

Plain Docker Compose services for the local AI stack. These are **not** NixOS
OCI containers; NixOS only enables Docker, the NVIDIA CDI toolkit, and the data
directories.

## Services

| Service | URL | Data |
|---|---|---|
| Unsloth Studio/API | http://127.0.0.1:8000 | `/mnt/cold-storage/HomeLab/unsloth` |
| JupyterLab | http://127.0.0.1:8888 | same |
| ComfyUI | http://127.0.0.1:8188 | `/mnt/cold-storage/HomeLab/comfyui` |
| n8n | http://127.0.0.1:5678 | `/mnt/cold-storage/HomeLab/n8n` |

All ports bind to loopback only. The containers share the Docker network
`homelab`, so n8n can reach `http://unsloth:8000` and
`http://comfyui:8188`.

## First start

```bash
cd /etc/nixos/HomeLab
cp .env.example .env
chmod 600 .env

# Set real passwords and generate the n8n key.
openssl rand -hex 32   # paste into N8N_ENCRYPTION_KEY
$EDITOR .env

docker compose up -d
docker compose ps
docker compose logs -f unsloth
```

Wait for Unsloth to print its ready message. Open http://127.0.0.1:8000 and
sign in as `unsloth` with `UNSLOTH_STUDIO_PASSWORD`; change it when prompted.

The containers use `restart: unless-stopped`, so they return automatically when
Docker starts at boot. `docker compose down` keeps them stopped.

## API key

1. In Unsloth Studio, open the avatar menu → **Settings → API**.
2. Create a key and copy the `sk-unsloth-…` value. It is shown only once.
3. Load a model in Studio.
4. Store the key for native clients:

```bash
sudo install -d -m 0700 /var/lib/hermes
sudo sh -c 'umask 077; printf "UNSLOTH_STUDIO_AUTH_TOKEN=%s\n" "sk-unsloth-..." > /var/lib/hermes/unsloth.env'
sudo systemctl restart hermes-agent

install -d -m 0700 ~/.config/unsloth
printf 'export UNSLOTH_STUDIO_AUTH_TOKEN=%s\n' 'sk-unsloth-...' > ~/.config/unsloth/env
chmod 600 ~/.config/unsloth/env
```

The shell file is sourced by the dotfiles `.zshenv` for OpenCode.

Verify:

```bash
curl -s http://127.0.0.1:8000/v1/models \
  -H "Authorization: Bearer $UNSLOTH_STUDIO_AUTH_TOKEN"
```

`default` is accepted as a model name. Use the exact `id` from `/v1/models` if
you want to pin a specific loaded model.

## n8n

Open http://127.0.0.1:5678 and create the owner account. The encryption key in
`.env` protects saved credentials; back it up with the n8n data directory.

## ComfyUI

Put models under:

```text
/mnt/cold-storage/HomeLab/comfyui/models/
```

The `user/`, `custom_nodes/`, and `custom_venv/` directories persist custom
nodes and their Python dependencies. The container is recreated by Compose, so
only these bind mounts survive.

## Updating images

The images are pinned by digest. To refresh:

```bash
docker buildx imagetools inspect unsloth/unsloth:studio
docker buildx imagetools inspect ghcr.io/oxc/comfyui:latest-cu130
```

Put the new digest into `compose.yaml`, then:

```bash
docker compose pull
docker compose up -d
```

n8n is pinned by version tag; bump `docker.n8n.io/n8nio/n8n:2.49.5` explicitly.

## GPU check

```bash
docker run --rm --device nvidia.com/gpu=all \
  nvidia/cuda:12.9.1-base-ubuntu24.04 nvidia-smi
```

If this fails, the CDI device spec is missing. NixOS generates it with
`hardware.nvidia-container-toolkit.enable = true` in
`nixos/modules/hardware/nvidia.nix`; a reboot is required after changing it.
The Compose services request the same device with
`devices: ["nvidia.com/gpu=all"]`.

## NTFS caveat

All data is on the NTFS cold-storage drive as requested. SQLite (n8n) and the
ComfyUI Python venv are the fragile parts. If either misbehaves, move that one
directory to a Docker named volume or a Btrfs path. Keep backups of the n8n data
directory and encryption key.

## Useful commands

```bash
docker compose ps
docker compose logs -f
docker compose restart unsloth
docker compose down
docker compose up -d
```
