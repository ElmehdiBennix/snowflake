# Desktop shared NTFS storage and HomeLab data directories.
{ ... }:

{
  # Kernel NTFS support so Windows-formatted drives mount read-write.
  boot.supportedFilesystems = [ "ntfs" ];

  # Shared NTFS storage, mounted with the in-kernel ntfs3 driver.
  # nofail keeps boot working if a drive is unplugged; automount mounts on
  # first access instead of blocking the boot.
  fileSystems."/mnt/external-storage" = {
    device = "/dev/disk/by-uuid/A810C8EA10C8C114";
    fsType = "ntfs3";
    options = [
      "uid=1000"
      "gid=100"
      "umask=022"
      "iocharset=utf8"
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=10s"
    ];
  };

  fileSystems."/mnt/cold-storage" = {
    device = "/dev/disk/by-uuid/78E2938CE2934CEE";
    fsType = "ntfs3";
    options = [
      "uid=1000"
      "gid=100"
      "umask=022"
      "iocharset=utf8"
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=10s"
    ];
  };

  # HomeLab bind-mount sources. The leading `-` lets boot continue when the
  # cold-storage drive is missing. Ownership comes from the NTFS mount
  # (uid=1000, gid=100), so tmpfiles never tries to chown on NTFS.
  systemd.tmpfiles.rules = [
    "-d /mnt/cold-storage/HomeLab 0755 - - -"

    "-d /mnt/cold-storage/HomeLab/unsloth 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/unsloth/workspace 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/unsloth/studio 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/unsloth/host 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/unsloth/huggingface 0755 - - -"

    "-d /mnt/cold-storage/HomeLab/comfyui 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/models 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/input 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/output 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/user 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/custom_nodes 0755 - - -"
    "-d /mnt/cold-storage/HomeLab/comfyui/custom_venv 0755 - - -"

    ];
}
