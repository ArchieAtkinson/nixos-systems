{
  config,
  lib,
  pkgs,
  hostname,
  ...
}:

let
  cfg = config.modules.syncthing;

  # Single source of truth for peer device IDs. Adding a host is one line here;
  # the folder membership below is derived from this set.
  peers = {
    xps = "VTFCUO2-DK47Z33-26NK3LQ-OTESVKJ-JBJCYJ6-7XR3QXU-CUSGOPT-764SPQC";
    framework = "QDL6O2M-5VDQY75-IPSIHW4-27LW5UZ-FYUE73F-MHBQTGV-43N5C55-EFO25AN";
    cubed = "2KKSDJK-ODKPCD3-5WNW5O6-COVYBDL-PJG3V23-6GHVT6S-KIS6QVT-LVJEGQM";
  };

  notesDevices = lib.filter (name: name != hostname) (lib.attrNames peers);
in
{
  options.modules.syncthing = {
    enable = lib.mkEnableOption "Enable Syncthing";
  };

  config = lib.mkIf cfg.enable {
    # Per-host identity lives in sops so the device ID survives reinstalls.
    # Kept in a host-scoped file encrypted only to this host's key + admin.
    sops.secrets."syncthing_key_${hostname}" = {
      sopsFile = ./. + "/resources/hosts/${hostname}.yaml";
    };
    sops.secrets."syncthing_cert_${hostname}" = {
      sopsFile = ./. + "/resources/hosts/${hostname}.yaml";
    };

    services.syncthing = {
      enable = true;
      openDefaultPorts = true;
      user = "archie";
      dataDir = "/home/archie/.local/share/syncthing";
      configDir = "/home/archie/.config/syncthing";
      key = config.sops.secrets."syncthing_key_${hostname}".path;
      cert = config.sops.secrets."syncthing_cert_${hostname}".path;

      # Keep the declarative config authoritative; without these, changes made
      # in the web GUI silently drift from (and get reverted by) the module.
      overrideDevices = true;
      overrideFolders = true;

      settings = {
        devices = lib.mapAttrs (_name: id: { inherit id; }) peers;
        folders = {
          "Notes" = {
            path = "/home/archie/notes";
            devices = notesDevices;
          };
        };
      };
    };
  };
}
