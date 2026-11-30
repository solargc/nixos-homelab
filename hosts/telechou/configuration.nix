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

  # node_exporter (common.nix), for Prometheus on cosmotron.
  networking.firewall.allowedTCPPorts = [ 9100 ];

  # --- SSH host keys on /var (stable identity across restarts) ---------------
  services.openssh.hostKeys = [
    {
      type = "ed25519";
      path = "/var/lib/ssh/ssh_host_ed25519_key";
    }
  ];

  # --- Immich: photos --------------------------------------------------------
  # Web + phone app on http://10.0.0.3:2283. Accounts are created in the web
  # page (the first visitor becomes admin): no Nix secret needed. The database
  # (PostgreSQL) and cache (Redis) are set up by the module, on /var, reached
  # through local sockets (no passwords).
  services.immich = {
    enable = true;
    host = "0.0.0.0"; # listen on the network, not only inside the VM (default: localhost)
    openFirewall = true; # port 2283 in this VM's firewall
    # Photos, thumbnails and videos go to the shared folder (homelab's ZFS dataset).
    mediaLocation = "/srv/photos/immich";
    # Face / object search: off for now (lighter, no model download from the
    # internet). Can be turned on later.
    machine-learning.enable = false;
  };

  # Fixed user/group IDs for immich. The files on homelab's dataset are owned by
  # these numbers, so they must never change (e.g. if /var is ever recreated).
  users.users.immich.uid = 2283;
  users.groups.immich.gid = 2283;

  # Create the media folder, owned by immich, only accessible by immich.
  # (The module only does this itself for its default /var/lib/immich.)
  systemd.tmpfiles.settings."10-immich-media"."/srv/photos/immich".d = {
    user = "immich";
    group = "immich";
    mode = "0700";
  };

  system.stateVersion = "26.05";
}
