# Native creative applications: video, photo, audio, and media tooling.
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    davinci-resolve # unfree; allowed by nixpkgs.config.allowUnfree
    ffmpeg
    gimp # 3.2.x, matching the pinned PhotoGIMP config
    obs-studio
  ];
}
