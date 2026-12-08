# Desktop performance tuning: swap, kernel sysctls, schedulers, and power.
{ pkgs, ... }:

{
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  boot.kernel.sysctl = {
    "vm.vfs_cache_pressure" = 50;
    "vm.swappiness" = 100;
    "vm.max_map_count" = 2147483642;
    "net.core.default_qdisc" = "cake";
    "net.ipv4.tcp_congestion_control" = "bbr";
  };

  # CachyOS-style responsiveness: auto-nice background work with the CachyOS
  # ruleset, and load the gaming-oriented sched_ext scheduler at boot.
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  systemd.services.scx-lavd = {
    description = "scx_lavd sched_ext CPU scheduler";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.scx.rustscheds}/bin/scx_lavd";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  # Power-profile switching for Noctalia and desktop power modes.
  services.tuned = {
    enable = true;
    ppdSupport = true;
  };

  # DDC/CI monitor brightness and settings via ddcutil.
  hardware.i2c.enable = true;
  users.users.rambeau.extraGroups = [ "i2c" ];
}
