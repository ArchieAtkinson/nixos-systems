{
  config,
  lib,
  pkgs,
  hostname,
  ...
}:

let
  cfg = config.modules.sops;
in
{

  options.modules.sops = {
    enable = lib.mkEnableOption "Enable sops";
  };

  config = lib.mkIf cfg.enable {
    sops.defaultSopsFile = ./resources/secrets.yaml;
    sops.age.keyFile = "/home/archie/.config/sops/age/keys.txt";
    sops.secrets.vpn_auth = { };
    sops.secrets.vpn_ca = { };
    # Syncthing key/cert secrets are declared by modules/syncthing.nix, only
    # when that module is enabled, so sops can be used without Syncthing.
    sops.secrets.opencode_go_key = {
      owner = "archie";
      mode = "0400";
    };
  };
}
