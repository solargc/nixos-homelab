# nixos-homelab

NixOS configuration for my homelab. Infrastructure:

- `homelab` – the physical machine (ThinkCentre M75q Tiny as host)
- `cosmotron` – microVM for experiments and monitoring (Node Exporter, Prometheus and Grafana)
- `telechou` – microVM for household apps

A single flake manages the physical host and two microVMs, keeping household apps and monitoring isolated. This setup also provides an environment to experiment with VM networking and persistent storage.

Disko defines the host ZFS disk layout for installation, and microvm.nix manages the guests. Routine configuration changes are deployed from a laptop over SSH with nixos-rebuild.

```sh
nixos-rebuild switch --flake .#homelab --target-host homelab --sudo
```

This is a personal config and a learning project, built with Claude assistance.
