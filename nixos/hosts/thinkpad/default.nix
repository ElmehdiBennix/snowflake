# ThinkPad host placeholder.
# Replace hardware-configuration.nix with the output of nixos-generate-config
# before switching the laptop to this host.
{ ... }:

{
  imports = [
    ./hardware-configuration.nix

    ../../modules/core.nix
    ../../modules/desktop/session.nix
    ../../modules/desktop/integration.nix
    ../../modules/apps/cli.nix
    ../../modules/apps/gui.nix
  ];

  networking.hostName = "nixos-thinkpad";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
}
