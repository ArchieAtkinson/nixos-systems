{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.modules.fw-dev;
in
{

  options.modules.fw-dev = {
    enable = lib.mkEnableOption "Enable Firmware Dev Software";
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      kicad
      nrf-udev
      sdrpp
      minicom
      popsicle
    ];

    # Temporarily removed until the J-Link source download works again with
    # curl >= 8.23 (fetchurl resume + POST). Restore nrfconnect and
    # segger-jlink together with:
    #   nixpkgs.config.permittedInsecurePackages = [ "segger-jlink-qt4-970" ];
    #   nixpkgs.config.segger-jlink.acceptLicense = true;
    # https://github.com/NixOS/nixpkgs/issues/580434

  };
}
