# Desktop host: AMD Ryzen + NVIDIA RTX 3090.
{ ... }:

{
  imports = [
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
  ];

  networking.hostName = "nixos-desktop";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
}
