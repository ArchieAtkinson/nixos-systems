{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.modules.yazi;
in
{

  options.modules.yazi = {
    enable = lib.mkEnableOption "Enable Yazi";
  };

  config = lib.mkIf cfg.enable {
    programs.yazi = {
      enable = true;
      shellWrapperName = "y";
      # The `y` wrapper is provided by the chezmoi fish config.
      enableFishIntegration = false;
    };
  };
}
