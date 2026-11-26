{
  description = "telechou: NixOS home server, installed and deployed from a laptop";

  # Where the building blocks come from. Each input is pinned to an exact
  # commit in flake.lock, so the same lock file always gives the same system.
  inputs = {
    # Packages + NixOS modules, stable release branch.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    # Declarative disk partitioning. nixos-anywhere uses it to partition and
    # format the disk at install time; NixOS then uses it to mount the disk.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs"; # reuse our nixpkgs, no second copy
    };
  };

  # What this flake provides (list it with `nix flake show`).
  outputs = { self, nixpkgs, disko, ... }: {
    # The server, referenced on the command line as `.#telechou`.
    nixosConfigurations.telechou = nixpkgs.lib.nixosSystem {
      modules = [
        disko.nixosModules.disko # adds the `disko.devices` options
        ./hosts/telechou/configuration.nix
      ];
    };
  };
}
