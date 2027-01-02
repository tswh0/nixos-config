{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./silent-gaming.nix
  ];

  # ============================================================================
  # Nix, Nixpkgs & Flake Management
  # ============================================================================
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];

  nix = {
    # Keep background rebuilds & cleanup from stuttering running games
    daemonCPUSchedPolicy = "idle";
    daemonIOSchedClass = "idle";

    # Scheduled store deduplication instead of slowing down every build
    optimise = {
      automatic = true;
      dates = [ "weekly" ];
    };

    # Pin `nix shell nixpkgs#...` and NIX_PATH to this flake's nixpkgs
    registry.nixpkgs.flake = inputs.nixpkgs;
    nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];

    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      extra-substituters = [ "https://cache.lantian.pub/lantian" ];
      extra-trusted-public-keys = [
        "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      ];
    };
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

  programs.git = {
    enable = true;
    config = {
      user = {
        name = "tom";
        email = "120112635+tswh0@users.noreply.github.com";
      };
      init.defaultBranch = "main";
      credential."https://github.com".helper = [
        ""
        "!/run/current-system/sw/bin/gh auth git-credential"
      ];
      credential."https://gist.github.com".helper = [
        ""
        "!/run/current-system/sw/bin/gh auth git-credential"
      ];
    };
  };

  # ============================================================================
  # Bootloader, Kernel, Scheduler & Memory
  # ============================================================================
  boot = {
    loader = {
      timeout = 5;
      efi.canTouchEfiVariables = true;
      grub = {
        enable = true;
        device = "nodev";
        efiSupport = true;
        useOSProber = false; # Static Windows entry below avoids os-prober scan & log spam
        extraEntries = ''
          menuentry "Windows Boot Manager" --class windows --class os {
            insmod part_gpt
            insmod fat
            search --no-floppy --fs-uuid --set=root E9F2-088D
            chainloader /EFI/Microsoft/Boot/bootmgfw.efi
          }
        '';
        default = "saved";  # Remember last booted OS (NixOS or Windows)
        configurationLimit = 10;
        # Crisp ~2.25x larger GRUB menu on 4K display without resolution flicker
        font = "${pkgs.liberation_ttf}/share/fonts/truetype/LiberationMono-Regular.ttf";
        fontSize = 36;
      };
    };

    # Faster, flicker-free boot with early Intel Arc KMS & graphical Plymouth splash
    initrd.kernelModules = [ "xe" ];
    plymouth.enable = true;
    consoleLogLevel = 3;
    kernelParams = [ "quiet" "splash" "rd.systemd.show_status=auto" "udev.log_priority=3" ];

    # CachyOS Zen 4 kernel (Ryzen 8600G) + ntsync for Proton
    kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-zen4;
    kernelModules = [ "ntsync" ];

    # Zram & gaming/network VM tuning
    kernel.sysctl = {
      "vm.page-cluster" = 0;
      "vm.watermark_boost_factor" = 0;
      "vm.swappiness" = 150;
      "vm.vfs_cache_pressure" = 50;
      "net.core.default_qdisc" = "fq";
      "net.ipv4.tcp_congestion_control" = "bbr";
    };

    tmp.cleanOnBoot = true;
  };

  # Fallback GRUB entry with stock NixOS LTS kernel in case CachyOS kernel regresses
  specialisation.stock-kernel.configuration = {
    system.nixos.tags = [ "stock-kernel" ];
    boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
    # Linux 6.18 LTS folds Promontory 21 into xhci_pci (no separate xhci_pci_prom21 module)
    boot.initrd.availableKernelModules = lib.mkForce [
      "nvme" "ahci" "xhci_pci" "usb_storage" "usbhid" "sd_mod"
    ];
    services.scx-loader.enable = lib.mkForce false;
  };

  services.scx-loader = {
    enable = true;
    config.default_sched = "scx_lavd";
  };

  # Compressed in-RAM swap (prevents OOM during shader compilation / gaming)
  zramSwap.enable = true;

  # ============================================================================
  # Filesystems, Storage & Game Drives
  # ============================================================================
  services.fstrim.enable = true;
  services.smartd.enable = true; # Monitor NVMe & SSD health

  fileSystems."/mnt/Spiele-Schnell" = {
    device = "/dev/disk/by-uuid/3be3caaf-9c1a-4f7a-8176-3cdf6beb2708";
    fsType = "ext4";
    options = [ "defaults" "noatime" "nofail" "x-systemd.device-timeout=5s" "x-gvfs-show" ];
  };

  fileSystems."/mnt/Spiele-Slow" = {
    device = "/dev/disk/by-uuid/1e88da32-55e1-483a-9f17-10cde54ff51a";
    fsType = "ext4";
    options = [ "defaults" "noatime" "nofail" "x-systemd.device-timeout=5s" "x-gvfs-show" ];
  };

  # WebDAV mount (HomeCloud) via davfs2 with on-demand systemd automount
  services.davfs2 = {
    enable = true;
    settings.globalSection = {
      use_locks = false;    # Server does not advertise WebDAV LOCK
      gui_optimize = true;  # Faster directory browsing in GNOME Files
      ask_auth = false;     # Never hang waiting for stdin on automount
    };
  };

  fileSystems."/mnt/HomeCloud" = {
    device = "https://dav.ewlf.de";
    fsType = "davfs";
    options = [
      "_netdev"
      "nofail"
      "x-systemd.automount"
      "x-systemd.idle-timeout=300"
      "x-systemd.mount-timeout=15s"
      "uid=tom"
      "gid=users"
      "file_mode=0600"
      "dir_mode=0700"
      "x-gvfs-show"
    ];
  };

  # ============================================================================
  # Networking, Locale & Time
  # ============================================================================
  networking = {
    hostName = "nixos";
    networkmanager.enable = true;
    firewall.enable = true;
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
  services.xserver = {
    xkb = {
      layout = "de";
      variant = "";
    };
    excludePackages = [ pkgs.xterm ];
  };

  # ============================================================================
  # Desktop Environment, Fonts, Audio & Services
  # ============================================================================
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  environment.gnome.excludePackages = with pkgs; [
    epiphany        # Web
    yelp            # Help
    gnome-user-docs # Help pages
    gnome-tour
    gnome-music
    gnome-contacts
    gnome-maps
    gnome-weather
  ];
  programs.seahorse.enable = false; # Passwords and Keys GUI (keeps gnome-keyring)

  # Declarative GNOME appearance, extensions & keybindings
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/interface" = {
          color-scheme = "default";
          accent-color = "purple";
        };
        "org/gnome/desktop/background" = {
          color-shading-type = "solid";
          picture-options = "zoom";
          picture-uri = "file:///run/current-system/sw/share/backgrounds/gnome/blobs-l.svg";
          picture-uri-dark = "file:///run/current-system/sw/share/backgrounds/gnome/blobs-d.svg";
          primary-color = "#322842";
          secondary-color = "#B82B4F";
        };
        "org/gnome/desktop/peripherals/mouse" = {
          accel-profile = "flat"; # 1:1 raw cursor feel for gaming
        };
        "org/gnome/desktop/session" = {
          idle-delay = lib.gvariant.mkUint32 0; # Disable screen blanking
        };
        "org/gnome/settings-daemon/plugins/power" = {
          sleep-inactive-ac-type = "nothing"; # Never auto-suspend on AC
        };
        "org/gnome/settings-daemon/plugins/color" = {
          night-light-enabled = true;
        };
        "org/gnome/desktop/notifications" = {
          show-in-lock-screen = false; # Hide notification previews while locked
        };
        "org/gnome/desktop/wm/preferences" = {
          button-layout = "appmenu:minimize,maximize,close";
        };
        "org/gnome/desktop/wm/keybindings" = {
          # Alt+Tab switches individual windows; Super+Tab keeps grouped app switching
          switch-applications = [ "<Super>Tab" ];
          switch-applications-backward = [ "<Shift><Super>Tab" ];
          switch-windows = [ "<Alt>Tab" ];
          switch-windows-backward = [ "<Shift><Alt>Tab" ];
        };
        "org/gtk/Settings/FileChooser" = {
          sort-directories-first = true;
        };
        "org/gtk/gtk4/Settings/FileChooser" = {
          sort-directories-first = true;
        };
        "org/gnome/shell" = {
          disable-user-extensions = false;
          enabled-extensions = [
            "appindicatorsupport@rgcjonas.gmail.com"
            "blur-my-shell@aunetx"
            "clipboard-indicator@tudmotu.com"
            "dash-to-dock@micxgx.gmail.com"
            "hidetopbar@mathieu.bidon.ca"
            "tilingshell@ferrarodomenico.com"
          ];
          favorite-apps = [
            "org.gnome.Nautilus.desktop"
            "org.gnome.Console.desktop"
            "helium.desktop"
            "com.github.iwalton3.jellyfin-mpv-shim.desktop"
            "steam.desktop"
            "discord.desktop"
            "antigravity-app.desktop"
          ];
        };
        "org/gnome/shell/keybindings" = {
          # Remove <Super>v from Notification Center (keeps <Super>m)
          toggle-message-tray = [ "<Super>m" ];
        };
        "org/gnome/shell/extensions/clipboard-indicator" = {
          enable-keybindings = true;
          toggle-menu = [ "<Super>v" ];
          cache-only-favorites = true; # Keep history in RAM only (avoid saving passwords to disk)
          clear-on-boot = true;
        };
        "org/gnome/shell/extensions/hidetopbar" = {
          enable-intellihide = false;                # Always auto-hide top bar
          mouse-sensitive = true;                    # Reveal when mouse hits top edge
          mouse-sensitive-fullscreen-window = false; # Don't pop down during fullscreen games
          hot-corner = true;                         # Keep top-left hot corner active when hidden
          show-in-overview = true;
        };
        "org/gnome/shell/extensions/dash-to-dock" = {
          dock-position = "BOTTOM";
          dock-fixed = false;
          autohide = true;
          intellihide = false;            # Always auto-hide bottom dock
          autohide-in-fullscreen = false; # Stay hidden during fullscreen games
          show-mounts = false;            # Keep mounted drives in Files instead of dock
        };
      };
    }
  ];

  fonts.packages = with pkgs; [
    liberation_ttf         # Metric-compatible Windows core fonts for Proton/Steam
    noto-fonts
    noto-fonts-color-emoji
  ];

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services.printing.enable = true;
  services.fwupd.enable = true; # Firmware updates for NVMe, UEFI & peripherals

  # ============================================================================
  # Graphics & Hardware (Intel Arc B580 + Controllers)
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

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
    MESA_SHADER_CACHE_MAX_SIZE = "20G"; # Larger shader cache to cut Arc recompile stutter
    NIXOS_OZONE_WL = "1";               # Keep Electron/Chromium apps native Wayland at crisp 4K
  };

  # Controller permissions (Steam Input + broad udev rules) & /dev/ntsync uaccess
  hardware.steam-hardware.enable = true;
  services.udev.packages = [
    pkgs.game-devices-udev-rules
    # Numbered < 73 so systemd's 73-seat-late.rules grants TAG+="uaccess" to the active desktop user
    (pkgs.writeTextDir "lib/udev/rules.d/70-ntsync.rules" ''
      KERNEL=="ntsync", MODE="0660", TAG+="uaccess"
    '')
  ];

  # ============================================================================
  # Gaming Stack
  # ============================================================================
  programs.steam = {
    enable = true;
    gamescopeSession = {
      enable = true;
      args = [
        "-w" "2560" "-h" "1440"
        "-W" "3840" "-H" "2160"
        "-r" "60"
        "-F" "fsr"
      ];
    };
    extest.enable = true;       # Fixes Steam Input under Wayland
    protontricks.enable = true; # Proton prefix helper
    remotePlay.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
    extraCompatPackages = [
      inputs.proton-cachyos.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };

  programs.gamescope = {
    enable = true;
    # Must stay false on NixOS when launching gamescope/scb from Steam: the setcap
    # wrapper in /run/wrappers/bin fails inside Steam's bubblewrap sandbox
    # ("failed to inherit capabilities: Operation not permitted").
    capSysNice = false;
  };

  programs.nix-ld.enable = true; # Helps third-party launchers & mod tools run

  # ============================================================================
  # Users
  # ============================================================================
  users.users."tom" = {
    isNormalUser = true;
    description = "Tom";
    extraGroups = [ "networkmanager" "wheel" "gamemode" "davfs2" ];
  };

  # ============================================================================
  # Applications & System Packages
  # ============================================================================
  # Secrets management (age-encrypted secrets in ./secrets/; private key is root-only)
  sops = {
    defaultSopsFile = ./secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/key.txt";

    secrets = {
      "cliamp/navidrome_url" = { };
      "cliamp/navidrome_user" = { };
      "cliamp/navidrome_password" = { };
      "webdav/homecloud_user" = { };
      "webdav/homecloud_password" = { };
      "jellyfin_users_json" = {
        sopsFile = ./secrets/jellyfin-users.json;
        format = "binary";
        owner = "tom";
        group = "users";
        mode = "0600";
      };
    };

    templates = {
      # Rendered in /run/secrets/rendered (never written as root into /home/tom)
      "cliamp-config.toml" = {
        owner = "tom";
        group = "users";
        mode = "0600";
        content = ''
          theme = ""
          visualizer = "ClassicLED"
          shuffle = true
          provider = navidrome

          [navidrome]
          url = "${config.sops.placeholder."cliamp/navidrome_url"}"
          user = "${config.sops.placeholder."cliamp/navidrome_user"}"
          password = "${config.sops.placeholder."cliamp/navidrome_password"}"

          [soundcloud]
          enabled = true
          user = "sozialconstruct"
        '';
      };

      # Quoted fields protect special characters (like '#') in davfs2 secrets
      "davfs2-secrets" = {
        owner = "root";
        group = "root";
        mode = "0600";
        content = ''
          /mnt/HomeCloud "${config.sops.placeholder."webdav/homecloud_user"}" "${config.sops.placeholder."webdav/homecloud_password"}"
        '';
      };
    };
  };

  # Install /etc/davfs2/secrets as a real 0600 root file (mount.davfs rejects symlinks)
  system.activationScripts.davfs2Secrets = {
    deps = [ "setupSecrets" "etc" ];
    text = ''
      src="${config.sops.templates."davfs2-secrets".path}"
      if [ -f "$src" ]; then
        ${pkgs.coreutils}/bin/install -d -m 0755 -o root -g root /etc/davfs2
        ${pkgs.coreutils}/bin/install -m 0600 -o root -g root "$src" /etc/davfs2/secrets
      fi
    '';
  };

  # Sync user-level configs strictly as `tom` (no root scripts writing into /home/tom)
  systemd.user.services.user-config-sync = {
    description = "Sync cliamp, Jellyfin MPV Shim, and GNOME bookmark configs as user";
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "tom";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      # 1. Link cliamp config to sops-rendered file in /run/secrets/rendered
      cliamp_src="${config.sops.templates."cliamp-config.toml".path}"
      if [ -r "$cliamp_src" ]; then
        ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/cliamp"
        ${pkgs.coreutils}/bin/ln -sfn "$cliamp_src" "$HOME/.config/cliamp/config.toml"
      fi

      # 2. Seed Jellyfin MPV Shim login if missing or empty
      jf_dir="$HOME/.config/jellyfin-mpv-shim"
      jf_target="$jf_dir/users.json"
      jf_src="${config.sops.secrets."jellyfin_users_json".path}"
      if [ -r "$jf_src" ] && { [ ! -f "$jf_target" ] || ${pkgs.gnugrep}/bin/grep -q '"credentials": \[\]' "$jf_target"; }; then
        ${pkgs.coreutils}/bin/install -d -m 0755 "$jf_dir"
        ${pkgs.coreutils}/bin/install -m 0600 "$jf_src" "$jf_target"
        ${pkgs.coreutils}/bin/rm -f "$jf_target.bak"
      fi

      # 3. Pin /mnt/HomeCloud in GNOME Files sidebar while preserving existing bookmarks
      gtk_dir="$HOME/.config/gtk-3.0"
      bookmarks="$gtk_dir/bookmarks"
      entry="file:///mnt/HomeCloud HomeCloud"
      ${pkgs.coreutils}/bin/install -d -m 0700 "$gtk_dir"
      if [ ! -f "$bookmarks" ]; then
        printf '%s\n' "$entry" > "$bookmarks"
      elif ! ${pkgs.gnugrep}/bin/grep -qF "file:///mnt/HomeCloud" "$bookmarks"; then
        printf '%s\n' "$entry" >> "$bookmarks"
      fi

      # 4. Sync ScopeBuddy global 1440p -> 4K FSR Gamescope defaults (`scb -- %command%`)
      scb_cfg="${pkgs.writeText "scb.conf" ''
        # Global ScopeBuddy defaults: render at 1440p max, upscale to 4K 60Hz with FSR
        # Per-game overrides can be placed in ~/.config/scopebuddy/AppID/<appid>.conf
        SCB_GAMESCOPE_ARGS="-w 2560 -h 1440 -W 3840 -H 2160 -r 60 -F fsr -f"
      ''}"
      ${pkgs.coreutils}/bin/install -d -m 0755 "$HOME/.config/scopebuddy/AppID"
      ${pkgs.coreutils}/bin/ln -sfn "$scb_cfg" "$HOME/.config/scopebuddy/scb.conf"
    '';
  };

  environment.shellAliases = {
    sops-edit = "sudo SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt sops /home/tom/nixos-config/secrets/secrets.yaml";
  };

  # Helium browser policies & preconfigured extensions (writes /etc/chromium/policies,
  # does not install Chromium itself)
  programs.chromium = {
    enable = true;
    extraOpts.ExtensionSettings =
      let
        heliumExt = {
          installation_mode = "normal_installed";
          # Helium strips prodversion for privacy, so direct clients2.google.com returns
          # noupdate; Helium's own proxy handles extension updates cleanly and privately.
          update_url = "https://services.helium.imput.net/ext/";
        };
      in
      {
        "nngceckbapebfimnlniiiahkandclblb" = heliumExt; # Bitwarden Password Manager
        "beakmhbijpdhipnjhnclmhgjlddhidpe" = heliumExt; # linkding extension
        "mnjggcdmjocbbbhaepdhchncahnbgone" = heliumExt; # SponsorBlock for YouTube
      };
  };

  environment.systemPackages = with pkgs; [
    # Gaming & launchers
    mangohud
    protonup-qt
    scopebuddy
    heroic
    lutris

    # GPU, hardware & system diagnostics
    vulkan-tools
    libva-utils
    nvtopPackages.intel
    intel-gpu-tools
    btop
    pciutils
    usbutils

    # CLI / GitHub / Secrets
    gh
    sops
    age
    fastfetch
    mc

    # GNOME extensions
    gnomeExtensions.appindicator
    gnomeExtensions.blur-my-shell
    gnomeExtensions.clipboard-indicator
    gnomeExtensions.dash-to-dock
    gnomeExtensions.hide-top-bar
    gnomeExtensions.tiling-shell

    # Browsers & apps
    discord
    cliamp
    jellyfin-mpv-shim
    inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity
    inputs.antigravity.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli
  ];

  # ============================================================================
  # NixOS State Version (do not change after initial install)
  # ============================================================================
  system.stateVersion = "26.11";
}
