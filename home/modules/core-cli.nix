{
  config,
  lib,
  pkgs,
  ...
}:

let
  local = pkgs.callPackage ./../pkgs { inherit (pkgs) lib; };
  cfg = config.modules.core-cli;
in
{

  options.modules.core-cli = {
    enable = lib.mkEnableOption "Enable Core CLI Programs";
  };

  config = lib.mkIf cfg.enable {
    modules.yazi.enable = true;

    home.packages = with pkgs; [
      fish
      fishPlugins.pure
      fishPlugins.sponge
      helix
      wl-clipboard-rs # Required for Helix
      glow
      lazygit
      zellij
      typos-lsp
      local.berth
      just
      git
      wget
      devenv
      marksman
    ];

    # Fish is configured from the chezmoi dotfiles (dotfiles/dot_config/fish),
    # not Home Manager. `programs.fish` always writes
    # ~/.config/fish/config.fish, which would clobber the chezmoi-managed file,
    # so fish itself is installed above and configured from the dotfiles repo.
    # The direnv hook and yazi `y` wrapper live there too, which is why the
    # per-program `enableFishIntegration` options are disabled.

    programs.direnv = {
      enable = true;
      silent = true;
      nix-direnv.enable = true;
      enableFishIntegration = false;
    };

  };
}
