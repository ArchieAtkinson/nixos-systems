{
  config,
  lib,
  pkgs,
  ...
}:

let
  local = pkgs.callPackage ./../pkgs { inherit (pkgs) lib; };
  cfg = config.modules.core-gui;
in
{

  options.modules.core-gui = {
    enable = lib.mkEnableOption "Enable Core GUI Programs";
  };

  config = lib.mkIf cfg.enable {

    programs.zen-browser = {
      enable = true;
    };

    home.packages = with pkgs; [
      kickoff
      hyprlock
      ghostty
      swayidle
      local.df
    ];
  };
}
