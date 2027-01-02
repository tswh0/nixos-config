{ config, pkgs, ... }:

let
  gpuCard = "/sys/class/drm/card0/device";
  # 130 W sweet spot for Arc B580 in Mini-ITX (~2-5% FPS diff vs 190 W stock, big noise drop)
  gpuPowerCapUw = "130000000";

  # GameMode hooks run as user `tom` (in `gamemode` group); arc-b580-quiet grants
  # group-write on power_profile at boot so these transitions actually succeed.
  gamemodeStart = pkgs.writeShellScript "gamemode-silent-start" ''
    for p in ${gpuCard}/tile0/gt*/freq0/power_profile; do
      [ -w "$p" ] && echo base > "$p" || true
    done
  '';

  gamemodeEnd = pkgs.writeShellScript "gamemode-silent-end" ''
    for p in ${gpuCard}/tile0/gt*/freq0/power_profile; do
      [ -w "$p" ] && echo power_saving > "$p" || true
    done
  '';
in
{
  # ============================================================================
  # Silent Mini-ITX Power, Thermal & Acoustic Tuning
  # (ASRock B650I Lightning WiFi + Ryzen 5 8600G + Intel Arc B580 LE)
  # ============================================================================

  # 1. Load writable Nuvoton NCT6686D/NCT6687D driver for ASRock B650I fan control (CoolerControl)
  boot.extraModulePackages = [ config.boot.kernelPackages.nct6687d ];
  boot.kernelModules = [ "nct6687" ];
  boot.blacklistedKernelModules = [ "nct6683" ];
  boot.extraModprobeConfig = ''
    options nct6687 force=1
  '';

  # 2. Enable deep PCIe ASPM (L1/L1.2) to cut Arc B580, B650 chipset & NVMe idle heat
  boot.kernelParams = [
    "pcie_aspm.policy=powersupersave"
  ];

  # 3. Safety net: if Realtek RTL8125 2.5GbE ever drops link under powersupersave,
  #    uncomment to disable ASPM only on the NIC while keeping it for GPU/NVMes:
  # services.udev.extraRules = ''
  #   ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10ec", ATTR{device}=="0x8125", ATTR{link/l1_2_aspm}="0", ATTR{link/l1_aspm}="0"
  # '';

  # 4. Configure Arc B580 quiet defaults at boot & allow `gamemode` group to toggle SLPC profile
  #    Note: If you later configure a power cap inside the LACT GUI, disable this service
  #    so only one tool writes power1_cap.
  systemd.services.arc-b580-quiet = {
    description = "Configure Intel Arc B580 quiet power cap and SLPC power_saving profile";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-udev-settle.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for cap in ${gpuCard}/hwmon/hwmon*/power1_cap; do
        [ -w "$cap" ] && echo ${gpuPowerCapUw} > "$cap"
      done
      for p in ${gpuCard}/tile0/gt*/freq0/power_profile; do
        if [ -w "$p" ]; then
          echo power_saving > "$p"
          ${pkgs.coreutils}/bin/chgrp gamemode "$p"
          ${pkgs.coreutils}/bin/chmod 0664 "$p"
        fi
      done
    '';
  };

  # 5. GPU monitoring & optional per-game control GUI (Intel `xe` support)
  services.lact.enable = true;

  # 6. Dynamic CPU/case fan curves driven by composite GPU + CPU + B650 chipset temps
  programs.coolercontrol.enable = true;

  # 7. CPU EPP power profiles (integrates with GNOME Quick Settings & GameMode)
  services.power-profiles-daemon.enable = true;

  # 8. GameMode: stay quiet on desktop, unlock performance + GPU `base` profile in games
  #    Launch Steam games with: gamemoderun mangohud %command%
  programs.gamemode = {
    enable = true;
    settings = {
      general = {
        renice = 10;
        desiredgov = "powersave";    # Keep amd-pstate-epp active
        defaultgov = "powersave";
        desiredprof = "performance"; # Switch PPD/EPP to performance while gaming
        defaultprof = "balanced";    # Return to balanced on desktop
      };
      custom = {
        start = "${gamemodeStart}";
        end = "${gamemodeEnd}";
      };
    };
  };

  # 9. Thermal, power, and undervolt stability-testing tools
  environment.systemPackages = with pkgs; [
    lm_sensors
    powertop
    stress-ng
  ];
}
