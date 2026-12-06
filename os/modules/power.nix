{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.modules.power;
in

{
  options.modules.power = {
    enable = mkEnableOption "Enable Power Profiles Daemon with a quiet default profile";

    profile = mkOption {
      type = types.enum [ "power-saver" "balanced" "performance" ];
      default = "power-saver";
      description = "Power profile applied at boot. PPD always starts in 'balanced', so a oneshot restores this on every start.";
    };
  };

  config = mkIf cfg.enable {
    services.power-profiles-daemon.enable = true;

    environment.systemPackages = [ pkgs.power-profiles-daemon ];

    # Not a fixed throttle: the profile selects the governor/EPP bias, so clocks
    # and fans still ramp under load and settle back when idle.
    systemd.services.set-power-profile = {
      description = "Set the default power profile";
      wantedBy = [ "multi-user.target" ];
      after = [ "power-profiles-daemon.service" ];
      requires = [ "power-profiles-daemon.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.power-profiles-daemon}/bin/powerprofilesctl set ${cfg.profile}";
      };
    };
  };
}
