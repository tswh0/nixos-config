{
  description = "NixOS 26.11 Gaming Setup with CachyOS Kernel, Proton, Helium & Antigravity";

  inputs = {
    # Fixed 6-month stable release
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Prebuilt CachyOS kernels (DO NOT add nixpkgs.follows here!)
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    # Prebuilt Proton-CachyOS Steam compatibility tool
    proton-cachyos.url = "github:Daaboulex/proton-cachyos-nix";

    # Helium Browser (prebuilt upstream release)
    helium = {
      url = "github:schembriaiden/helium-browser-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Google Antigravity (Desktop App / Hub, IDE, and CLI)
    antigravity.url = "github:Hy4ri/antigravity-flake";

    # Secrets management (age-encrypted secrets in git, decrypted at activation)
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        inputs.sops-nix.nixosModules.sops
        ./configuration.nix
      ];
    };
  };
}
