# Snowflake docs

Current guides for this NixOS setup. Older session logs and assessments are in
[`archive/`](archive/).

## Current

- [HomeLab AI stack](homelab-ai-stack.md) — Docker Compose services for
  Unsloth Studio, ComfyUI, and n8n, plus the native Hermes Agent.
- [NixOS beginner workflow](nixos-beginner-workflow.md) — permanent and
  temporary packages, rebuilding, updating flakes, rollback, and services.
- [Multi-machine NixOS layout](multi-machine-nixos.md) — desktop/ThinkPad
  host split, modules, the `/etc/nixos` link, and adding another machine.
- [Shared NTFS storage](storage-ntfs-shared.md) — declarative mounts, GParted,
  `ntfs3` options, Steam/Proton, HomeLab data, and recovery.

## Archive

These are historical. Paths, packages, and services may no longer exist.

- [2026-11-20 — Audio, Steam, Xwayland and gaming tuning](archive/2026-11-20-audio-steam-gaming.md)
- [Dual-boot assessment](archive/dual-boot-assessment.md)
- [Security assessment](archive/security-assessment.md)
- [Unstable/stable, Docker NVIDIA, llama-swap, and Hermes](archive/unstable-stable-llama-docker.md)
