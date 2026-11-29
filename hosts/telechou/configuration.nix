# telechou: a microVM on homelab for the household apps (photos first).
#
# Same pattern as cosmotron (see hosts/cosmotron/configuration.nix for the
# details): tmpfs root, homelab's /nix/store shared read-only, a persistent
# /var volume, fixed address on the VM network.
#
# New here: the DATA doesn't live in the VM. It stays in homelab's ZFS
# dataset data/telechou/photos (150G quota, snapshots, backups later) and is
# shared into the VM as a folder. The VM can be rebuilt without touching it.
{ ... }:

{
  imports = [
    ../../modules/common.nix
  ];

  networking.hostName = "telechou";

  # --- VM hardware -----------------------------------------------------------
  microvm = {
    hypervisor = "qemu";
    vcpu = 4;
    mem = 6144; # MiB: room for Immich (and its database) later

    interfaces = [
      {
        type = "tap";
        id = "vm-telechou"; # vm-* = plugged into homelab's bridge
        mac = "02:00:00:00:00:03";
      }
    ];

    shares = [
      # homelab's /nix/store, read-only.
      {
        proto = "virtiofs";
        tag = "ro-store";
        source = "/nix/store";
        mountPoint = "/nix/.ro-store";
      }
      # The photos: homelab's /srv/telechou/photos (ZFS dataset), writable.
      {
        proto = "virtiofs";
        tag = "photos";
        source = "/srv/telechou/photos";
        mountPoint = "/srv/photos";
      }
    ];

    # Persistent /var: logs, SSH host keys, and later Immich's database.
    # Lives in homelab's ZFS dataset vms/telechou (20G quota).
    volumes = [
      {
        image = "var.img"; # /var/lib/microvms/telechou/var.img on homelab
        mountPoint = "/var";
        size = 8192; # MiB
      }
    ];
  };

  # --- Network ---------------------------------------------------------------
  networking.useNetworkd = true;
  networking.useDHCP = false;
  systemd.network.networks."10-lan" = {
    matchConfig.MACAddress = "02:00:00:00:00:03";
    address = [ "10.0.0.3/24" ];
    gateway = [ "10.0.0.1" ];
    dns = [ "192.168.178.1" ]; # the FRITZ!Box
  };

  # --- SSH host keys on /var (stable identity across restarts) ---------------
  services.openssh.hostKeys = [
    {
      type = "ed25519";
      path = "/var/lib/ssh/ssh_host_ed25519_key";
    }
  ];

  system.stateVersion = "26.05";
}
