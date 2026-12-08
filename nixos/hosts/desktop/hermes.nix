# Native Hermes Agent, pointed at the Unsloth Studio container.
#
# Hermes stays outside Docker so its dashboard and local tool access keep
# working. It reaches Unsloth through the loopback port published by
# nixos/HomeLab/compose.yaml.
{ ... }:

{
  services.hermes-agent = {
    enable = true;
    addToSystemPackages = true;

    settings = {
      model = {
        provider = "custom";
        default = "default";
        base_url = "http://127.0.0.1:8000/v1";
        key_env = "UNSLOTH_STUDIO_AUTH_TOKEN";
      };
      toolsets = [ "all" ];
    };

    backend = {
      mode = "dashboard";
      host = "127.0.0.1";
      port = 9119;
    };

    hermesHomeFiles = {
      "SOUL.md" = "You are a helpful local AI operator. Prefer local tools and never expose credentials.";
    };
  };

  # The API key is created in Unsloth Studio and stored outside the Nix store.
  # The leading `-` keeps the unit valid before the file exists.
  systemd.services.hermes-agent = {
    after = [ "docker.service" ];
    wants = [ "docker.service" ];
    serviceConfig.EnvironmentFile = [ "-/var/lib/hermes/unsloth.env" ];
  };
}
