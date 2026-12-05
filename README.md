# nixos-homelab

NixOS configuration for my homelab. Infrastructure:

- `homelab` – the physical machine (ZFS, microVM host)
- `cosmotron` – microVM for experiments and monitoring
- `telechou` – microVM for household apps

Built with [disko](https://github.com/nix-community/disko) and
[microvm.nix](https://github.com/microvm-nix/microvm.nix). Deployed from a laptop:

```sh
nixos-rebuild switch --flake .#homelab --target-host homelab --sudo
```

This is a personal config, built with Claude assistance.
