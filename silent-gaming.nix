{ config, pkgs, ... }:

let
  gpuCard = "/sys/class/drm/card0/device";
  # 150 W power cap for Arc B580 (good balance of acoustics & performance vs 190 W stock);
  # idle acoustics/power stay low via SLPC `power_saving` + PCIe ASPM.
  gpuPowerCapUw = "150000000";

  # GameMode hooks run as user `tom` (in `gamemode` group); arc-b580-quiet grants
  # group-write on power_profile at boot so these transitions actually succeed.
  gamemodeStart = pkgs.writeShellScript "gamemode-silent-start" ''
    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set performance || true
    for p in ${gpuCard}/tile0/gt*/freq0/power_profile; do
      [ -w "$p" ] && echo base > "$p" || true
    done
  '';

  gamemodeEnd = pkgs.writeShellScript "gamemode-silent-end" ''
    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced || true
    for p in ${gpuCard}/tile0/gt*/freq0/power_profile; do
      [ -w "$p" ] && echo power_saving > "$p" || true
    done
  '';

  # Declarative CoolerControl quiet curves for ASRock B650I (nct6686)
  # fan1 = CPU cooler fan (CPU_FAN1), fan2 = Case exhaust fan (CPU_FAN2/WP)
  coolerControlConfig = pkgs.writeText "coolercontrol-config.toml" ''
    [devices]

    [legacy690]

    [device-settings."7bfee7e15e0af819a1c74ac2f088d69197bdae5f361d2af4da2960c931be3cc7"]
    fan1 = { profile_uid = "quiet-cpu" }
    fan2 = { profile_uid = "quiet-case-mix" }

    [[profiles]]
    uid = "0"
    name = "Unmanaged"
    p_type = "Default"
    function_uid = "0"

    [[profiles]]
    uid = "quiet-cpu"
    name = "Quiet CPU"
    p_type = "Graph"
    function_uid = "quiet-smooth"
    temp_source = { temp_name = "temp1", device_uid = "e37daf6bdd417cbe72738b205c716738d54019f05ea1de98fd19dbcfe143fe5f" }
    speed_profile = [ [40.0, 25], [62.0, 25], [70.0, 42], [78.0, 62], [85.0, 85], [90.0, 100] ]

    [[profiles]]
    uid = "quiet-case-gpu"
    name = "Quiet Case (GPU)"
    p_type = "Graph"
    function_uid = "quiet-smooth"
    temp_source = { temp_name = "temp2", device_uid = "aef74cc286256264aa0ddf888c657fa34c68b50d6431366b6beee7a8c257242f" }
    speed_profile = [ [40.0, 25], [52.0, 28], [62.0, 42], [72.0, 60], [82.0, 85], [90.0, 100] ]

    [[profiles]]
    uid = "quiet-case-cpu"
    name = "Quiet Case (CPU)"
    p_type = "Graph"
    function_uid = "quiet-smooth"
    temp_source = { temp_name = "temp1", device_uid = "e37daf6bdd417cbe72738b205c716738d54019f05ea1de98fd19dbcfe143fe5f" }
    speed_profile = [ [40.0, 25], [65.0, 28], [75.0, 48], [85.0, 75], [90.0, 100] ]

    [[profiles]]
    uid = "quiet-case-mix"
    name = "Quiet Case (Max CPU+GPU)"
    p_type = "Mix"
    function_uid = "0"
    mix_function_type = "Max"
    member_profile_uids = [ "quiet-case-gpu", "quiet-case-cpu" ]

    [[functions]]
    uid = "0"
    name = "Default Function"
    f_type = "Identity"

    [[functions]]
    uid = "quiet-smooth"
    name = "Quiet Smooth"
    f_type = "Standard"
    duty_minimum = 2
    duty_maximum = 10
    response_delay = 3
    deviance = 3.0
    only_downward = false

    [settings]
    apply_on_boot = true
    liquidctl_integration = false
    hide_duplicate_devices = true
    no_init = false
    startup_delay = 2
    compress_payload = true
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

  # 4. Configure Arc B580 defaults at boot (150 W power cap + SLPC power_saving when idle)
  #    and allow `gamemode` group to toggle SLPC profile in games.
  #    Note: If you later configure a custom power cap inside LACT, disable power1_cap here
  #    so only one tool writes it.
  systemd.services.arc-b580-quiet = {
    description = "Configure Intel Arc B580 150 W power cap and SLPC power_saving profile";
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

  # 6. Dynamic CPU/case fan curves driven by composite GPU + CPU temps
  programs.coolercontrol.enable = true;

  systemd.services.coolercontrold = {
    restartTriggers = [ coolerControlConfig ];
    preStart = ''
      ${pkgs.coreutils}/bin/install -d -m 0755 -o root -g root /etc/coolercontrol
      ${pkgs.coreutils}/bin/install -m 0644 -o root -g root ${coolerControlConfig} /etc/coolercontrol/config.toml
    '';
  };

  # 7. CPU EPP power profiles (integrates with GNOME Quick Settings & GameMode)
  services.power-profiles-daemon.enable = true;

  # 8. GameMode: stay quiet on desktop, unlock CPU performance + GPU `base` profile in games
  programs.gamemode = {
    enable = true;
    settings = {
      general = {
        renice = 10;
        desiredgov = "powersave"; # Keep amd-pstate-epp active (EPP switched via powerprofilesctl)
        defaultgov = "powersave";
      };
      custom = {
        start = "${gamemodeStart}";
        end = "${gamemodeEnd}";
      };
    };
  };

  # Automatically engage GameMode for any Steam game (without keeping idle Steam in GameMode)
  systemd.user.services.steam-gamemode-watcher = {
    description = "Automatically activate GameMode while any Steam game is running";
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "tom";
    serviceConfig = {
      Type = "simple";
      Restart = "on-failure";
      RestartSec = 5;
    };
    script = ''
      gm_pid=""
      cleanup() {
        if [ -n "$gm_pid" ]; then
          kill "$gm_pid" 2>/dev/null || true
          wait "$gm_pid" 2>/dev/null || true
          gm_pid=""
        fi
      }
      trap cleanup EXIT INT TERM

      while true; do
        if ${pkgs.procps}/bin/pgrep -f "reaper SteamLaunch AppId=" >/dev/null 2>&1; then
          if [ -z "$gm_pid" ] || ! kill -0 "$gm_pid" 2>/dev/null; then
            ${pkgs.gamemode}/bin/gamemoded -r >/dev/null 2>&1 &
            gm_pid=$!
          fi
        elif [ -n "$gm_pid" ]; then
          cleanup
        fi
        ${pkgs.coreutils}/bin/sleep 3
      done
    '';
  };

  # 9. Thermal, power, and undervolt stability-testing tools
  environment.systemPackages = with pkgs; [
    lm_sensors
    powertop
    stress-ng
  ];
}
