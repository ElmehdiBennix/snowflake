# Shared desktop session: login manager, Niri, Wayland, and input defaults.
{ config, pkgs, ... }:

{
  # greetd/Tuigreet replaces a heavyweight desktop display manager.
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session --sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions --xsessions ${config.services.displayManager.sessionData.desktops}/share/xsessions --session-wrapper '${config.services.displayManager.sessionData.wrapper}'";
        user = "greeter";
      };
    };
  };

  # Niri session and Wayland integration.
  programs.niri.enable = true;

  # Bluetooth support for bluetui and desktop Bluetooth controls.
  hardware.bluetooth.enable = true;

  # Qt platform integration.
  qt.enable = true;
  qt.platformTheme = "qt5ct";

  # GTK/Qt/Noctalia session values.
  environment.sessionVariables = {
    QT_QPA_PLATFORM = "wayland";
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    GTK_THEME = "adw-gtk3-dark";
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
  };

  # Keyboard layout for X11-compatible clients and login/session tools.
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Create standard Desktop, Downloads, Documents, Pictures, and related
  # directories for the graphical session.
  systemd.user.services.xdg-user-dirs = {
    description = "Update XDG user directories";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.xdg-user-dirs}/bin/xdg-user-dirs-update";
    };
  };
}
