# Desktop virtualization: Docker for HomeLab containers and libvirt for VMs.
{ pkgs, ... }:

{
  virtualisation.docker.enable = true;
  virtualisation.libvirtd.enable = true;

  programs.virt-manager.enable = true;

  users.users.rambeau.extraGroups = [
    "docker"
    "libvirtd"
  ];

  # The HomeLab stack is plain Docker Compose; see nixos/HomeLab/compose.yaml.
  # Do not add virtualisation.oci-containers entries for those services.
  environment.systemPackages = with pkgs; [
    docker-compose
  ];
}
