{
  description = "Rambeau's modular NixOS systems: desktop and ThinkPad";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    hermes-agent.url = "github:NousResearch/hermes-agent";
    spicetify-nix.url = "github:Gerg-L/spicetify-nix";

    # PhotoGIMP is a config overlay, not a flake. Pinned to the commit that
    # adds GIMP 3.2 support (upstream master, 2026-10-25).
    photogimp = {
      url = "github:Diolinux/PhotoGIMP/fc61a8f4518eaf18659b749e9464ff32b6607739";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      zen-browser,
      hermes-agent,
      spicetify-nix,
      photogimp,
      ...
    }:
    let
      hostSystem = "x86_64-linux";
    in
    {
      nixosConfigurations.desktop = nixpkgs.lib.nixosSystem {
        system = hostSystem;
        specialArgs = {
          inherit zen-browser spicetify-nix photogimp;
        };
        modules = [
          ./hosts/desktop/default.nix
          hermes-agent.nixosModules.default
          spicetify-nix.nixosModules.spicetify
        ];
      };

      nixosConfigurations.thinkpad = nixpkgs.lib.nixosSystem {
        system = hostSystem;
        modules = [ ./hosts/thinkpad/default.nix ];
      };
    };
}
