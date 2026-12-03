{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.modules.chezmoi;
in
{
  options.modules.chezmoi = {
    enable = lib.mkEnableOption "Enable chezmoi with the repo-root dotfiles submodule as source";
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      chezmoi
      age
    ];

    # Points chezmoi at the `dotfiles/` submodule instead of the default
    # `~/.local/share/chezmoi`. Encryption mirrors
    # `dotfiles/.chezmoi.toml.tmpl` (the source `chezmoi init` generates
    # from); keep the two in sync if the template changes.
    xdg.configFile."chezmoi/chezmoi.toml".text = ''
      sourceDir = "${config.home.homeDirectory}/nixos-systems/dotfiles"
      encryption = "age"
      [age]
          identity = "${config.home.homeDirectory}/.config/sops/age/keys.txt"
          recipient = "age145alqayw6lv5qvxj5sftwrv4ptdwj4dlrzt0gy2ffpxen4hc0fdqxtpu2s"
    '';
  };
}
