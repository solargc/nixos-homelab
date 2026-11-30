# cosmotron: a microVM on homelab, the experiments / programming playground.
#
# This is an ordinary NixOS configuration: microvm.nix turns it into a small
# VM (qemu) that homelab starts as a systemd service (microvm@cosmotron).
# Started from homelab's config: see `microvm.vms.cosmotron` there.
#
# Storage:
#   /           tmpfs (in RAM): wiped at every VM restart. Fine: it's rebuilt
#               from this file each time.
#   /nix/store  homelab's store, shared read-only (no copy of the packages).
#   /var        a 1 GiB disk image on homelab, in the ZFS dataset vms/cosmotron
#               (/var/lib/microvms/cosmotron/var.img): logs, SSH host keys,
#               service data. This is what survives restarts.
{ ... }:

{
  imports = [
    # Same admin user, SSH key and settings as homelab.
    ../../modules/common.nix
  ];

  networking.hostName = "cosmotron";

  # --- VM hardware -----------------------------------------------------------
  microvm = {
    hypervisor = "qemu"; # the default, written out to be explicit
    vcpu = 4;
    mem = 3072; # MiB

    # One network card, connected to homelab's "microvm" bridge through a tap
    # device named vm-cosmotron. The MAC is made up: the leading 02 marks a
    # "locally administered" address, so it can't clash with a real card.
    interfaces = [
      {
        type = "tap";
        id = "vm-cosmotron";
        mac = "02:00:00:00:00:02";
      }
    ];

    # homelab's /nix/store, read-only. virtiofs is faster than the 9p default.
    shares = [
      {
        proto = "virtiofs";
        tag = "ro-store";
        source = "/nix/store";
        mountPoint = "/nix/.ro-store";
      }
    ];

    # Persistent /var. Created automatically on first start (ext4).
    volumes = [
      {
        image = "var.img"; # relative to /var/lib/microvms/cosmotron on homelab
        mountPoint = "/var";
        size = 1024; # MiB
      }
    ];
  };

  # --- Network ---------------------------------------------------------------
  # Fixed address on the VM network 10.0.0.0/24; homelab (10.0.0.1) is the
  # gateway and NATs the traffic out to the home network and the internet.
  networking.useNetworkd = true;
  networking.useDHCP = false;
  systemd.network.networks."10-lan" = {
    matchConfig.MACAddress = "02:00:00:00:00:02";
    address = [ "10.0.0.2/24" ];
    gateway = [ "10.0.0.1" ];
    dns = [ "192.168.178.1" ]; # the FRITZ!Box
  };

  # --- SSH host keys ---------------------------------------------------------
  # Kept on /var instead of /etc/ssh (tmpfs), so the VM keeps the same identity
  # across restarts (otherwise: "REMOTE HOST IDENTIFICATION HAS CHANGED").
  services.openssh.hostKeys = [
    {
      type = "ed25519";
      path = "/var/lib/ssh/ssh_host_ed25519_key";
    }
  ];

  # --- First service: a hello page -------------------------------------------
  # Caddy on plain HTTP port 80, any hostname. "http://" = no automatic HTTPS.
  services.caddy = {
    enable = true;
    virtualHosts."http://:80".extraConfig = ''
      respond "hello from cosmotron"
    '';
  };
  # 80: Caddy. 9100: node_exporter (common.nix), for Prometheus.
  networking.firewall.allowedTCPPorts = [ 80 9100 ];

  system.stateVersion = "26.05";
}
