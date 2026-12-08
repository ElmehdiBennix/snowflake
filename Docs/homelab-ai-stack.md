# HomeLab AI stack

The local AI stack runs as **plain Docker Compose**, not NixOS OCI containers.
NixOS only provides Docker, the NVIDIA CDI toolkit, and the data directories.

- Compose file: `nixos/HomeLab/compose.yaml`
- Operations guide: `nixos/HomeLab/README.md`
- Hermes stays native so it can access the local machine.

## Architecture

```text
host
├── docker.service
│   ├── unsloth  127.0.0.1:8000 (Studio/API), 127.0.0.1:8888 (Jupyter)
│   ├── comfyui  127.0.0.1:8188
│   └── n8n      127.0.0.1:5678
│       all on the `homelab` bridge network
└── hermes-agent (native systemd)
    ├── dashboard 127.0.0.1:9119
    └── model     http://127.0.0.1:8000/v1
```

Why Hermes is native:

- It already runs as a hardened systemd service.
- It can use local tools, files, and the user session directly.
- Its dashboard keeps working on `127.0.0.1:9119`.
- It reaches Unsloth through the loopback port published by Compose.

Unsloth, ComfyUI, and n8n are container-first projects. Running them in Compose
keeps their GPU/Python environments reproducible without pretending they are
Nix packages.

## Services

| Service | Image | Ports | Data |
| --- | --- | --- | --- |
| `unsloth` | `unsloth/unsloth@sha256:7269f9…` | `127.0.0.1:8000`, `127.0.0.1:8888` | `/mnt/cold-storage/HomeLab/unsloth` |
| `comfyui` | `ghcr.io/oxc/comfyui@sha256:df2d01…` | `127.0.0.1:8188` | `/mnt/cold-storage/HomeLab/comfyui` |
| `n8n` | `docker.n8n.io/n8nio/n8n:2.49.5` | `127.0.0.1:5678` | `/mnt/cold-storage/HomeLab/n8n` |

Images are pinned by digest (except n8n, pinned by version tag). Update them
deliberately.

## GPU access

`modules/hardware/nvidia.nix` enables:

```nix
hardware.nvidia-container-toolkit.enable = true;
```

This generates the CDI device spec at boot. Compose requests the GPU with:

```yaml
devices:
  - nvidia.com/gpu=all
```

Verify after a reboot:

```bash
docker run --rm --device nvidia.com/gpu=all \
  nvidia/cuda:12.9.1-base-ubuntu24.04 nvidia-smi
```

The `unsloth` service also uses `ipc: host` and large `memlock`/`stack` limits,
which some training and inference workloads need.

## Data layout

Everything persistent is a bind mount on the cold-storage HDD:

```text
/mnt/cold-storage/HomeLab/
├── unsloth/
│   ├── workspace/       # /workspace in the container
│   ├── studio/          # /opt/unsloth-studio
│   ├── host/            # /workspace/host
│   └── huggingface/     # Hugging Face cache
├── comfyui/
│   ├── models/
│   ├── input/
│   ├── output/
│   ├── user/
│   ├── custom_nodes/
│   └── custom_venv/
└── n8n/                 # /home/node/.n8n
```

`hosts/desktop/storage.nix` creates these directories with
`systemd.tmpfiles.rules`, using the `-` prefix so boot still works when the
cold-storage drive is missing. Ownership comes from the NTFS mount
(`uid=1000,gid=100`).

There are no Docker named volumes for application data.

## First start

```bash
cd /etc/nixos/HomeLab
cp .env.example .env
chmod 600 .env

openssl rand -hex 32   # paste into N8N_ENCRYPTION_KEY
$EDITOR .env

docker compose up -d
docker compose ps
docker compose logs -f unsloth
```

`.env` holds:

- `UNSLOTH_STUDIO_PASSWORD` — initial Studio password for the `unsloth` account
- `JUPYTER_PASSWORD`
- `N8N_ENCRYPTION_KEY` — encrypts saved n8n credentials; back it up

It is gitignored and must not be committed.

Open:

- Unsloth Studio: <http://127.0.0.1:8000>
- JupyterLab: <http://127.0.0.1:8888>
- ComfyUI: <http://127.0.0.1:8188>
- n8n: <http://127.0.0.1:5678>

## Unsloth API key

1. In Unsloth Studio, open the avatar menu → **Settings → API**.
2. Create a key and copy the `sk-unsloth-…` value. It is shown once.
3. Load a model in Studio.
4. Write the key where native clients can read it:

```bash
sudo install -d -m 0700 /var/lib/hermes
sudo sh -c 'umask 077; printf "UNSLOTH_STUDIO_AUTH_TOKEN=%s\n" "sk-unsloth-..." \
  > /var/lib/hermes/unsloth.env'
sudo systemctl restart hermes-agent

install -d -m 0700 ~/.config/unsloth
sh -c 'umask 077; printf "export UNSLOTH_STUDIO_AUTH_TOKEN=%s\n" "sk-unsloth-..." \
  > ~/.config/unsloth/env'
```

`hosts/desktop/hermes.nix` loads `/var/lib/hermes/unsloth.env` through a
systemd `EnvironmentFile` with a `-` prefix, so the unit stays valid before the
file exists.

The dotfiles `.zshenv` sources `~/.config/unsloth/env` for shells and OpenCode.

Verify:

```bash
curl -s http://127.0.0.1:8000/v1/models \
  -H "Authorization: Bearer $UNSLOTH_STUDIO_AUTH_TOKEN"
```

Unsloth accepts `default` as the model name. Use the exact `id` from
`/v1/models` to pin a specific loaded model.

## Hermes

Configuration lives in `hosts/desktop/hermes.nix`:

```nix
settings.model = {
  provider = "custom";
  default = "default";
  base_url = "http://127.0.0.1:8000/v1";
  key_env = "UNSLOTH_STUDIO_AUTH_TOKEN";
};
```

The service orders itself after `docker.service` and restarts with:

```bash
sudo systemctl restart hermes-agent
systemctl status hermes-agent
journalctl -u hermes-agent -f
```

Hermes does not start the containers. If Unsloth is down, its requests fail
until `docker compose up -d` is run again.

## OpenCode

The real dotfiles live in `~/dotfiles`, not in this repository. The OpenCode
provider is:

```jsonc
{
  "providers": {
    "unsloth": {
      "name": "Unsloth Studio",
      "env": ["UNSLOTH_STUDIO_AUTH_TOKEN"],
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {
        "baseURL": "http://127.0.0.1:8000/v1"
      },
      "models": {
        "default": { "name": "Unsloth (loaded model)" }
      }
    }
  }
}
```

Select it with `/models` or `/model unsloth/default`. The API key comes from the
environment variable sourced by `.zshenv`.

## Boot behavior

Compose services use `restart: unless-stopped`:

- After `docker compose up -d`, they return when Docker starts at boot.
- `docker compose down` keeps them stopped.
- There is no NixOS unit that runs `docker compose up`.

If you want Compose to start the stack automatically after a fresh boot without
logging in, run `docker compose up -d` once. Docker's restart policy handles
the rest.

## Operations

```bash
cd /etc/nixos/HomeLab

docker compose ps
docker compose logs -f
docker compose restart unsloth
docker compose down
docker compose up -d
```

Changing `compose.yaml` requires `docker compose up -d` to recreate affected
containers. NixOS rebuilds do not manage these containers.

## Updating images

```bash
docker buildx imagetools inspect unsloth/unsloth:studio
docker buildx imagetools inspect ghcr.io/oxc/comfyui:latest-cu130
```

Put the new digest in `compose.yaml`, then:

```bash
docker compose pull
docker compose up -d
```

For n8n, bump the version tag explicitly.

## ComfyUI models and custom nodes

Models go under:

```text
/mnt/cold-storage/HomeLab/comfyui/models/
```

`user/`, `custom_nodes/`, and `custom_venv/` persist custom nodes and their
Python dependencies. The container's own filesystem is recreated by Compose.

## NTFS caveat

All data is on NTFS as requested. The fragile parts are:

- n8n's SQLite database (locking on NTFS)
- ComfyUI's Python virtual environment (symlinks and permissions)

If either misbehaves, move only that directory to a Docker named volume or a
Btrfs path, and update the bind mount. Keep backups of the n8n data directory
and its encryption key.

See [`storage-ntfs-shared.md`](storage-ntfs-shared.md) for mount details and
recovery.

## Troubleshooting

### Container has no GPU

```bash
docker run --rm --device nvidia.com/gpu=all \
  nvidia/cuda:12.9.1-base-ubuntu24.04 nvidia-smi
```

If this fails, the CDI device spec is missing. Check that
`hardware.nvidia.nix` is imported, that
`nvidia-container-toolkit-cdi-generator.service` succeeded, and reboot after
enabling `hardware.nvidia-container-toolkit.enable`.

```bash
systemctl status nvidia-container-toolkit-cdi-generator.service
ls /var/run/cdi
```

### Unsloth starts but the API returns 401

The API key is missing or wrong. Check:

```bash
docker compose logs --tail=100 unsloth
sudo systemctl show hermes-agent -p EnvironmentFiles
cat /var/lib/hermes/unsloth.env   # contains the secret; do not paste it
```

Create a new key in Studio if needed and restart Hermes.

### Models are not visible

Unsloth only serves loaded models. Load one in Studio, then:

```bash
curl -s http://127.0.0.1:8000/v1/models \
  -H "Authorization: Bearer $UNSLOTH_STUDIO_AUTH_TOKEN" | jq
```

### Port already in use

```bash
ss -ltnp | grep -E '8000|8188|8888|5678|9119'
```

Stop the conflicting service or change the Compose port mapping.

### Cold-storage drive missing

Boot still succeeds because mounts use `nofail`. The containers will fail or
create data elsewhere only if the bind-mount source is missing; restore the
drive, then:

```bash
ls /mnt/cold-storage/HomeLab
docker compose up -d
```
