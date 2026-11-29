{
  description = "NixOS homelab: a home server (and later its microVMs), installed and deployed from a laptop";

  # Where the building blocks come from. Each input is pinned to an exact
  # commit in flake.lock, so the same lock file always gives the same system.
  inputs = {
    # Packages + NixOS modules, stable release branch. Changing this name is a
    # release upgrade (then `nix flake update`); system.stateVersion stays.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Declarative disk partitioning. nixos-anywhere uses it to partition and
    # format the disk at install time; NixOS then uses it to mount the disk.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs"; # reuse our nixpkgs, no second copy
    };

    # Lightweight VMs defined as NixOS configurations. The `host` module lets
    # homelab run them; each VM imports the `microvm` module.
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # What this flake provides (list it with `nix flake show`).
  outputs = { self, nixpkgs, disko, microvm, ... }: {
    # The physical server, referenced on the command line as `.#homelab`.
    nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
      modules = [
        disko.nixosModules.disko # adds the `disko.devices` options
        microvm.nixosModules.host # adds the `microvm.vms` options (no VM yet)
        ./hosts/homelab/configuration.nix
      ];
    };
  };
}
