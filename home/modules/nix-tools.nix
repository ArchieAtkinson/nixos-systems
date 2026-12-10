{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.modules.nix-tools;
in
{

  options.modules.nix-tools = {
    enable = lib.mkEnableOption "Enable Nix Tooling";
  };

  config = lib.mkIf cfg.enable {

    programs.nix-index-database.comma.enable = true;

    home.packages = with pkgs; [
      nixfmt
      nixd
    ];

  };
}
