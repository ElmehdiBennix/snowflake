# Gaming: Steam, compatibility tooling, overlays, and streaming.
{ pkgs, ... }:

{
  programs.steam.enable = true;
  programs.steam.gamescopeSession.enable = true;
  programs.steam.extraCompatPackages = [ pkgs.proton-ge-bin ];

  programs.gamemode.enable = true;
  programs.gamemode.settings = {
    general.renice = 10;
    cpu = {
      desiredgov = "performance";
      defaultgov = "powersave";
    };
  };

  environment.systemPackages = with pkgs; [
    gamescope # micro-compositor: frame limiting, FSR, resolution scaling
    goverlay # GUI to configure MangoHud
    hydralauncher
    mangohud # on-screen FPS / frametime / GPU overlay
    protonplus # manage Proton-GE / compatibility tools
    protontricks # winetricks-style tweaks inside a game's Proton prefix
    sunshine # remote game/desktop streaming host
  ];
}
