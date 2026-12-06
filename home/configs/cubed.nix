{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  home.username = "archie";
  home.homeDirectory = "/home/archie";

  nixpkgs.config.allowUnfree = true;

  modules.core-cli.enable = true;
  modules.core-gui.enable = true;
  modules.nix-tools.enable = true;
  modules.opencode.enable = true;
  modules.chezmoi.enable = true;

  # Desktop basics only: search/navigation for hx, launcher and notifications
  # for niri. Everything else (helix, yazi, ghostty, zen, steam) comes from the
  # shared modules or the OS config.
  home.packages = with pkgs; [
    ripgrep
    fd
    bat
    fzf
    zoxide
    fuzzel
    mako
    unzip
    usbutils
  ];

  programs.home-manager.enable = true;

  # Pin to the release the system was installed with; check that release's notes before changing.
  home.stateVersion = "25.05";

}
