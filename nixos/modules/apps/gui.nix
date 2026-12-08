# Graphical desktop applications and theming.
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Themes, cursors, and session integration
    adw-gtk3
    bibata-cursors
    colloid-icon-theme
    gnome-themes-extra
    kdePackages.qt6ct
    libsForQt5.qt5ct
    noto-fonts-color-emoji
    papirus-icon-theme

    # Wayland and desktop utilities
    awww
    bluetui
    ddcutil
    easyeffects
    ghostty
    nirimon
    nirius
    noctalia
    nwg-look
    qpwgraph
    udiskie
    vicinae
    wiremix
    wl-clipboard
    xwayland-satellite

    # Media, documents, and notes
    foliate
    logseq
    mpv
    swayimg
    zathura

    # Files and general GUI applications
    bottles
    file-roller
    ffmpegthumbnailer
    gparted
    kdePackages.kdeconnect-kde
    keepassxc
    nautilus
    ntfs3g # mkntfs/ntfsfix so GParted can create and repair NTFS
    onlyoffice-desktopeditors
    stremio-linux-shell
    sushi
    vesktop
    xdg-user-dirs
    zed-editor
  ];
}
