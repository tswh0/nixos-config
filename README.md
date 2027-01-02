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

## Secrets (`sops-nix`)

Secrets live encrypted in `secrets/secrets.yaml` using `age`. To edit or add secrets:

```bash
cd ~/nixos-config && sops secrets/secrets.yaml
```

## Fresh Install / Restore

From a NixOS Live ISO (after partitioning and mounting the target disks to `/mnt`):

```bash
sudo nixos-install --flake github:tswh0/nixos-config#nixos
```

After first boot, restore your backed-up `age` private key to `~/.config/sops/age/keys.txt` (`chmod 600`) and run `nh os switch` so `sops-nix` decrypts and renders secret configs (like `~/.config/cliamp/config.toml`).

*(If restoring onto new drives, generate a fresh `hardware-configuration.nix` or update the partition UUIDs first.)*
