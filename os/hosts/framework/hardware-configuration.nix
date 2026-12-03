{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "nvme"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ "pinctrl_alderlake" ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.kernelParams = [ "i915.enable_psr=0" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/caeab1f0-cfa9-4a1c-8ef0-c22e02f5fb3c";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/7B1A-795F";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  swapDevices = [
    { device = "/dev/disk/by-uuid/ee432ce4-7a75-4093-bb4e-993c02b51409"; }
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  powerManagement.enable = true;
  powerManagement.powertop.enable = true;

  # Work around the PIXA3854 touchpad wedging after resume: a DesignWare I2C
  # transfer aborted on a "spurious STOP" leaves i2c-hid unresponsive even
  # though the device stays enumerated. Rebinding re-runs probe and restores it.
  # Upstream fix (not yet in 7.2): https://lore.kernel.org/all/20261110154330.78515-2-sarah.maedel@hetzner-cloud.de/
  # Tracking issue: https://github.com/FrameworkComputer/SoftwareFirmwareIssueTracker/issues/222
  powerManagement.resumeCommands = ''
    dev=i2c-PIXA3854:00
    drv=/sys/bus/i2c/drivers/i2c_hid_acpi

    if [ -e "/sys/bus/i2c/devices/$dev" ] && [ -e "$drv/bind" ]; then
      echo "pixa-resume: rebinding $dev after resume" > /dev/kmsg || true

      if [ -e "/sys/bus/i2c/devices/$dev/driver" ]; then
        echo "$dev" > "$drv/unbind" || true
        for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
          [ -e "/sys/bus/i2c/devices/$dev/driver" ] || break
          ${pkgs.coreutils}/bin/sleep 0.1
        done
      fi

      if echo "$dev" > "$drv/bind"; then
        echo "pixa-resume: rebind succeeded" > /dev/kmsg || true
      else
        echo "pixa-resume: rebind FAILED" > /dev/kmsg || true
      fi
    fi
  '';

  hardware.sensor.iio.enable = true;
  services.iio-niri = {
    enable = true;
    extraArgs = [
      "--monitor"
      "eDP-1"
    ];
  };

  services.thermald.enable = true;
  services.auto-cpufreq.enable = true;
  services.auto-cpufreq.settings = {
    battery = {
      governor = "performance";
      turbo = "auto";
    };
    charger = {
      governor = "performance";
      turbo = "auto";
    };
  };

  modules.lid-management.enable = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  hardware.fw-fanctrl = {
    enable = true;
    config = {
      defaultStrategy = "custom";
      strategies = {
        "custom" = {
          fanSpeedUpdateFrequency = 5;
          movingAverageInterval = 60;
          speedCurve = [
            {
              temp = 0;
              speed = 0;
            }
            {
              temp = 75;
              speed = 50;
            }
            {
              temp = 90;
              speed = 100;
            }
          ];
        };
      };
    };
  };

}
