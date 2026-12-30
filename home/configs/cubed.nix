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

  modules.lan-mouse = {
    enable = true;
    authorizedFingerprints = {
      "20:e7:68:3f:c0:19:6f:c1:dc:df:5c:10:b0:55:8e:95:3a:3b:36:1e:e6:03:07:93:df:5f:03:ad:c8:9b:a8:2e" = "framework";
    };
  };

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
