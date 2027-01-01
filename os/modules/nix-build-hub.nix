{
  config,
  lib,
  pkgs,
  hostname,
  ...
}:

let
  cfg = config.modules.nix-build-hub;

  hubHost = "cubed";
  cachePort = 5000;
  builderUser = "nix-builder";

  # Public half of the cache signing key; private half lives in
  # resources/hosts/cubed-build.yaml (sops).
  cachePublicKey = "cubed-1:8bPdietntqI90gOF0aoaF6f9kK7m1VKN4OHE4gaIXsg=";

  # Public halves of the per-client builder keys; private halves live in each
  # client's resources/hosts/<hostname>-build.yaml (sops).
  clientPublicKeys = {
    xps = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE8KZELILz1223+qVTMGmgqmXrJqqbVYJzqtj1uo75W4 nix-builder@xps";
    framework = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILEAIMXV9T+6V9DAvezOUT2SyU9Y3RlqPNGJFvoJU2Xe nix-builder@framework";
  };
in
{
  options.modules.nix-build-hub = {
    hub = lib.mkEnableOption "Act as a Nix remote builder and LAN binary cache";
    client = lib.mkEnableOption "Build on the Nix hub and substitute from its binary cache";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.hub {
      sops.secrets.nix_cache_key = {
        sopsFile = ./resources/hosts/cubed-build.yaml;
      };

      # Let remote builds use every core; the scheduler in the client asks for
      # this many jobs, while the daemon here enforces max-jobs = auto.
      nix.settings.max-jobs = "auto";
      nix.settings.cores = 0;
      nix.settings.trusted-users = [ builderUser ];

      services.nix-serve = {
        enable = true;
        # Perl nix-serve 0.2 is broken (missing Nix::Config); use the Rust port.
        package = pkgs.nix-serve-ng;
        port = cachePort;
        openFirewall = true;
        secretKeyFile = config.sops.secrets.nix_cache_key.path;
      };

      users.users.${builderUser} = {
        isNormalUser = true;
        openssh.authorizedKeys.keys = lib.attrValues clientPublicKeys;
      };
    })
    (lib.mkIf cfg.client {
      sops.secrets.nix_builder_key = {
        sopsFile = ./resources/hosts/${hostname}-build.yaml;
      };

      # VPN DNS replaces the router resolver, so cubed's LAN hostname is not
      # resolvable here. Keep in sync with cubed's IP in home/configs/framework.nix.
      networking.extraHosts = "192.168.0.67 cubed";

      nix.distributedBuilds = true;
      # Allow local builds too, so an unreachable hub falls back to building
      # locally. Use --max-jobs 0 for a remote-only build.
      nix.settings.max-jobs = "auto";

      nix.buildMachines = [
        {
          hostName = hubHost;
          system = "x86_64-linux";
          sshUser = builderUser;
          sshKey = config.sops.secrets.nix_builder_key.path;
          maxJobs = 64;
          speedFactor = 8;
          supportedFeatures = config.nix.settings.system-features;
        }
      ];

      # Trust the hub's SSH host key on first connection (LAN only) so the root
      # nix-daemon can connect without an interactive prompt.
      nix.envVars.NIX_SSHOPTS =
        "-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/var/lib/nix/known_hosts";
      systemd.tmpfiles.rules = [
        "d /var/lib/nix 0700 root root - -"
      ];

      nix.settings.substituters = [ "http://${hubHost}:${toString cachePort}" ];
      nix.settings.trusted-public-keys = [ cachePublicKey ];
    })
  ];
}
