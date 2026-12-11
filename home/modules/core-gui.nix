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

    # Open directories in a floating Ghostty running Yazi. The custom class is
    # matched by the niri window rule, and the entry shadows the yazi package's
    # Terminal=true desktop entry so fuzzel (Mod+D) launches it correctly.
    xdg.desktopEntries.yazi = {
      name = "Yazi";
      genericName = "File Manager";
      comment = "Terminal file manager in a floating Ghostty window";
      exec = "ghostty --class=com.archie.yazi -e yazi %F";
      icon = "yazi";
      terminal = false;
      categories = [
        "System"
        "FileManager"
        "Utility"
      ];
      mimeType = [ "inode/directory" ];
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications."inode/directory" = "yazi.desktop";
    };
  };
}
