# Command-line, development, and DevOps packages.
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Terminal CLI tools
    bat
    btop
    eza
    fastfetch
    fzf
    gdu
    gh
    git
    gnumake
    jq
    neovim
    rclone
    speedtest-go
    stow
    tldr
    tmux
    tesseract
    yazi
    zoxide

    # DevOps / virtualization CLI
    gh-dash
    lazygit
    lazydocker
    nvtopPackages.full
    sops
    age
    packer
    vagrant

    # Device and archive tooling
    android-tools
    openssl
    p7zip
    scrcpy
    sshfs
    unrar
    unzip
    zip

    # Local AI client
    opencode
  ];
}
