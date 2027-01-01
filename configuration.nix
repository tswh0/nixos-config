{ config, pkgs, inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
  ];

  # ============================================================================
  # Nix, Nixpkgs & Flake Management
  # ============================================================================
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    trusted-users = [ "root" "@wheel" ];
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
    ];
  };

  programs.nh = {
    enable = true;
    flake = "/home/tom/nixos-config";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 14d --keep 5";
    };
  };

  programs.git.enable = true;

  # ============================================================================
  # Bootloader, Kernel, Scheduler & Memory
  # ============================================================================
  boot.loader = {
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      useOSProber = true; # Auto-detects Windows
      configurationLimit = 10;
    };
  };

  # CachyOS Zen 4 kernel (Ryzen 8600G) + sched-ext gaming scheduler
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-zen4;

  services.scx-loader = {
    enable = true;
    config.default_sched = "scx_lavd";
  };

  # Compressed in-RAM swap (prevents OOM during shader compilation / gaming)
  zramSwap.enable = true;

  # ============================================================================
  # Filesystems & Game Drives
  # ============================================================================
  fileSystems."/mnt/Spiele-Schnell" = {
    device = "/dev/disk/by-uuid/3be3caaf-9c1a-4f7a-8176-3cdf6beb2708";
    fsType = "ext4";
    options = [ "defaults" "noatime" "nofail" "x-gvfs-show" ];
  };

  fileSystems."/mnt/Spiele-Slow" = {
    device = "/dev/disk/by-uuid/1e88da32-55e1-483a-9f17-10cde54ff51a";
    fsType = "ext4";
    options = [ "defaults" "noatime" "nofail" "x-gvfs-show" ];
  };

  # ============================================================================
  # Networking, Locale & Time
  # ============================================================================
  networking = {
    hostName = "nixos";
    networkmanager.enable = true;
  };

  time = {
    timeZone = "Europe/Berlin";
    hardwareClockInLocalTime = true; # Keep clock in sync with Windows dual-boot
  };

  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = {
      LC_ADDRESS = "de_DE.UTF-8";
      LC_IDENTIFICATION = "de_DE.UTF-8";
      LC_MEASUREMENT = "de_DE.UTF-8";
      LC_MONETARY = "de_DE.UTF-8";
      LC_NAME = "de_DE.UTF-8";
      LC_NUMERIC = "de_DE.UTF-8";
      LC_PAPER = "de_DE.UTF-8";
      LC_TELEPHONE = "de_DE.UTF-8";
      LC_TIME = "de_DE.UTF-8";
    };
  };

  console.keyMap = "de";
  services.xserver.xkb = {
    layout = "de";
    variant = "";
  };

  # ============================================================================
  # Desktop Environment, Audio & Printing
  # ============================================================================
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services.printing.enable = true;

  # ============================================================================
  # Graphics (Intel Arc B580)
  # ============================================================================
  hardware.enableRedistributableFirmware = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true; # Needed for Steam / Proton
    extraPackages = with pkgs; [
      intel-media-driver    # VA-API hardware video decode/encode
      vpl-gpu-rt            # Quick Sync / oneVPL for OBS & FFmpeg
      intel-compute-runtime # OpenCL / Level Zero
    ];
  };
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  # ============================================================================
  # Gaming Stack
  # ============================================================================
  programs.steam = {
    enable = true;
    gamescopeSession.enable = true;
    extraCompatPackages = [
      inputs.proton-cachyos.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };

  programs.gamemode.enable = true;
  programs.nix-ld.enable = true; # Helps third-party launchers & mod tools run

  # ============================================================================
  # Users
  # ============================================================================
  users.users."tom" = {
    isNormalUser = true;
    description = "Tom";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [ ];
  };

  # ============================================================================
  # Applications & System Packages
  # ============================================================================
  programs.firefox.enable = true;

  environment.systemPackages = with pkgs; [
    # Gaming & diagnostics
    mangohud
    protonup-qt
    heroic
    lutris
    vulkan-tools
    libva-utils

    # CLI / GitHub
    gh

    # Browsers & apps
    inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli
  ];

  # ============================================================================
  # NixOS State Version (do not change after initial install)
  # ============================================================================
  system.stateVersion = "26.11";
}
