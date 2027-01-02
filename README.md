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

Sensitive values (such as `cliamp` Navidrome credentials, `jellyfin-mpv-shim` login session, and HomeCloud WebDAV credentials) are managed with [`sops-nix`](https://github.com/Mic92/sops-nix) and stored encrypted under `secrets/` (`secrets/secrets.yaml`, `secrets/jellyfin-users.json`) using an `age` key defined in `.sops.yaml`. The private key stays strictly root-only at `/var/lib/sops-nix/key.txt` (`chmod 600`, backed up in a password manager) and is never committed to git. On every rebuild and boot, `sops-nix` decrypts the secrets into `/run/secrets` at activation time without ever writing plaintext credentials to git or the world-readable `/nix/store`.

To edit or add secrets (using the `sops-edit` shell alias):

```bash
sops-edit
# or:
sudo SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt sops ~/nixos-config/secrets/secrets.yaml
```

## Fresh Install / Restore

From a NixOS Live ISO (after partitioning and mounting the target disks to `/mnt`):

```bash
sudo nixos-install --flake github:tswh0/nixos-config#nixos
```

After first boot, restore your backed-up `age` private key to `/var/lib/sops-nix/key.txt` (`sudo install -d -m 0700 /var/lib/sops-nix && sudo install -m 0600 ...`) and run `nh os switch` so `sops-nix` decrypts and renders secret configs.

*(If restoring onto new drives, generate a fresh `hardware-configuration.nix` or update the partition UUIDs first.)*
