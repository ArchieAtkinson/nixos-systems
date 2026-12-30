{
  config,
  pkgs,
  hostname,
  ...
}:
{
  modules.common.enable = true;
  modules.nix-build-hub.hub = true;
  modules.gui.enable = true;
  modules.sops.enable = true;
  modules.user.archie = true;
  modules.audio.enable = true;
  modules.virtualisation.enable = true;
  modules.vpn.proton-vpn = true;
  modules.locale.GB = true;
  modules.syncthing.enable = true;
  modules.power.enable = true;
  modules.llm.enable = true;
  modules.llm.model = "qwen3-coder-30b";

  services.jellyfin = {
    enable = true;
    openFirewall = true;
  };

  programs.steam = {
    enable = true;
  };

  # RX 6700 (RDNA2) uses the in-kernel amdgpu driver; early KMS keeps Wayland
  # from starting on a blank output.
  hardware.graphics.enable = true;
  hardware.amdgpu.initrd.enable = true;
  services.xserver.videoDrivers = [ "amdgpu" ];

  # S3 (deep) resume has hung on this host; prefer s2idle for suspend.
  boot.kernelParams = [ "mem_sleep_default=s2idle" ];

  users.users.archie.extraGroups = [ "video" "render" ];

  networking.hostName = hostname;

  networking.firewall.allowedUDPPorts = [ 4242 ]; # lan-mouse

  environment.systemPackages = with pkgs; [
    home-manager
  ];

  imports = [
    ./hardware-configuration.nix
  ];

  # The installed system puts its ESP at /boot/efi; keep this in sync with
  # hardware-configuration.nix or the machine will not boot.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot/efi";

  # Root (ccb7...) prompts for the passphrase; the keyfile stored inside the
  # unlocked root then opens the swap partition (3d62...) without a second prompt.
  boot.initrd.secrets."/crypto_keyfile.bin" = null;
  boot.initrd.luks.devices."luks-ccb7e597-fdea-4409-ba8c-331e0c574e9c".device =
    "/dev/disk/by-uuid/ccb7e597-fdea-4409-ba8c-331e0c574e9c";
  boot.initrd.luks.devices."luks-3d62070b-8c50-42ae-9627-93e895b742b9" = {
    device = "/dev/disk/by-uuid/3d62070b-8c50-42ae-9627-93e895b742b9";
    keyFile = "/crypto_keyfile.bin";
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  environment.variables.NIXOS_OZONE_WL = "1";

  # Pin to the release the system was installed with; check that release's notes before changing.
  system.stateVersion = "25.11";

}
