# NixOS Gaming Config

NixOS 26.11 (Zokor) flake configuration for a gaming desktop (Ryzen 5 8600G + Intel Arc B580, GNOME on Wayland, CachyOS Zen 4 kernel + `scx_lavd`).

## Usage

Rebuild and switch using `nh`:

```bash
nh os switch
```

Update flake inputs and rebuild:

```bash
nh os switch --update
```

Or with standard `nixos-rebuild`:

```bash
sudo nixos-rebuild switch --flake ~/nixos-config#nixos
```

## Fresh Install / Restore

From a NixOS Live ISO (after partitioning and mounting the target disks to `/mnt`):

```bash
sudo nixos-install --flake github:tswh0/nixos-config#nixos
```

*(If restoring onto new drives, generate a fresh `hardware-configuration.nix` or update the partition UUIDs first.)*
