# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, inputs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Use Grub  boot loader.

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


  networking.hostName = "nixos"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Europe/Berlin";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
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

  # Enable the GNOME Desktop Environment.
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "de";
    variant = "";
  };

  # Configure console keymap
  console.keyMap = "de";

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    # jack.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."tom" = {
    isNormalUser = true;
    description = "Tom";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [
    #  thunderbird
    ];
  };

  # Install firefox.
  programs.firefox.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

# Enable Flakes, store optimisation & trust the prebuilt CachyOS kernel binary cache
nix.settings = {
  experimental-features = [ "nix-command" "flakes" ];
  auto-optimise-store = true;
  trusted-users = [ "root" "@wheel" ];
  extra-substituters = [ "https://cache.lantian.pub/lantian" ];
  extra-trusted-public-keys = [
    "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
  ];
};

# Nix helper (rebuilds & automatic weekly garbage collection)
programs.nh = {
  enable = true;
  flake = "/home/tom/nixos-config";
  clean = {
    enable = true;
    dates = "weekly";
    extraArgs = "--keep-since 14d --keep 5";
  };
};

# Git for managing this NixOS config repo
programs.git.enable = true;

# Compressed in-RAM swap to prevent OOM during shader compilation / gaming
zramSwap.enable = true;

# CachyOS Zen 4 kernel (for Ryzen 7000 / 9000) + sched-ext gaming scheduler
nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];
boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-zen4;
# boot.kernelPackages = pkgs.linuxPackages_latest;

# Optional: CachyOS-style userspace gaming scheduler (great for 1% lows)
services.scx-loader = {
  enable = true;
  config.default_sched = "scx_lavd";
};


# Keep system clock in sync when dual-booting with Windows
time.hardwareClockInLocalTime = true;

# Mount your two ext4 game disks (NixOS creates the /mnt folders & handles fsck pass 2 automatically)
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

# Intel Arc GPU acceleration, Vulkan, VA-API & compute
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

# Gaming stack (CachyOS Proton gets added here in Phase 4)
programs.steam = {
  enable = true;
  gamescopeSession.enable = true;
  extraCompatPackages = [
    inputs.proton-cachyos.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
};
programs.gamemode.enable = true;
programs.nix-ld.enable = true; # Helps third-party launchers/mod tools run

# Helpful gaming & system packages
environment.systemPackages = with pkgs; [
  # Gaming & diagnostics
  mangohud
  protonup-qt
  heroic
  lutris
  vulkan-tools
  libva-utils

  # GitHub CLI for managing/pushing this config repo
  gh

  # Helium Browser
  inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default

  # Antigravity Desktop App (Hub) & CLI (agy)
  inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity
  inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli
];


  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  # environment.systemPackages = with pkgs; [
  #   vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
  #   wget
  # ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}
