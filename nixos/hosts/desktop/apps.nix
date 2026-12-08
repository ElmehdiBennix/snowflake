# Desktop-only applications that need flake inputs: Zen Browser, Spicetify,
# and the PhotoGIMP configuration overlay for GIMP 3.2.
{
  pkgs,
  zen-browser,
  spicetify-nix,
  photogimp,
  ...
}:

let
  zen-browser-pkg = zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default;
  spicePkgs = spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  gimpConfigDir = "/home/rambeau/.config/GIMP/3.2";
  photogimpMarker = "${gimpConfigDir}/.photogimp-3.2-fc61a8f";
in
{
  environment.systemPackages = [ zen-browser-pkg ];

  # Spotify is installed by the spicetify-nix module as a patched package.
  # Do not add pkgs.spotify or spicetify-cli to systemPackages.
  # Themes and extensions are applied at build time: the patched Spotify lives
  # read-only in the Nix store, so there is no in-app installer. To add more,
  # pick names from `spicePkgs.extensions` / `spicePkgs.themes` and rebuild.
  programs.spicetify = {
    enable = true;

    enabledExtensions = with spicePkgs.extensions; [
      adblockify
      hidePodcasts
      keyboardShortcut
      shuffle
    ];
  };

  # PhotoGIMP is a configuration overlay, not a GIMP plugin. Seed it once into
  # GIMP 3.2's config directory; the marker prevents later rebuilds from
  # overwriting user changes.
  system.activationScripts.photogimp = {
    deps = [ "users" ];
    text = ''
      if [ ! -e "${photogimpMarker}" ]; then
        install -d -m 0755 -o rambeau -g users "${gimpConfigDir}"
        cp -a "${photogimp}/.config/GIMP/3.0/." "${gimpConfigDir}/"
        touch "${photogimpMarker}"
        chown -R rambeau:users "${gimpConfigDir}"
      fi
    '';
  };
}
