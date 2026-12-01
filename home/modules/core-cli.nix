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

    home.shell.enableFishIntegration = true;

    programs.fish = {
      enable = true;

      interactiveShellInit = ''
        fzf --fish | source
        set -U fish_expand_tilde 1
        set -U pure_enable_single_line_prompt true
        set -U fish_transient_prompt 1
        set -U pure_truncate_prompt_current_directory_keeps 1
        set -U sponge_delay 5
        set -U pure_enable_nixdevshell false
        alias cd="z"
        zoxide init fish | source
      '';

      functions = {
        fish_greeting = "";
        new_direnv = ''
          command echo "use flake" >.envrc
          command direnv allow .
        '';
        hibernate = ''
          nohup hyprlock >/dev/null 2>&1 &
          sleep 1
          systemctl hibernate
        '';
        j = "just -g $argv";
        reload = "source ~/.config/fish/config.fish";
      };
    };

    programs.direnv = {
      enable = true;
      silent = true;
      nix-direnv.enable = true;
    };

  };
}
