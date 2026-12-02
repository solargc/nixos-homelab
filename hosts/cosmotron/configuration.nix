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
      # Prometheus's history, on its own disk so it can't fill the small /var.
      # Disposable data (only graphs): lives with the VM, not in data/.
      {
        image = "prometheus.img"; # /var/lib/microvms/cosmotron/prometheus.img
        mountPoint = "/var/lib/prometheus2"; # Prometheus's state directory
        size = 4096; # MiB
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
  # --- Prometheus: collects and stores the metrics ----------------------------
  # Every 15 s it asks each machine's node_exporter (port 9100) for its numbers
  # and stores them with the time. Web page: http://10.0.0.2:9090
  # (Status → Targets: is every machine UP?). Grafana will read from it.
  services.prometheus = {
    enable = true;
    retentionTime = "30d"; # keep 30 days of history
    globalConfig.scrape_interval = "15s";
    scrapeConfigs = [
      {
        job_name = "node";
        static_configs = [
          {
            targets = [
              "10.0.0.1:9100" # homelab (from the VM network side)
              "10.0.0.2:9100" # cosmotron (itself)
              "10.0.0.3:9100" # telechou
            ];
          }
        ];
      }
    ];
  };

  # --- Grafana: dashboards ---------------------------------------------------
  # http://10.0.0.2:3000. Reads its data from Prometheus (it collects nothing
  # itself). First login: admin / admin, then Grafana asks for a new password
  # (stored hashed in its own database on /var, not in Nix). Change it at once.
  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_addr = "0.0.0.0"; # listen on the network (default: 127.0.0.1)
        http_port = 3000;
      };
      # Key Grafana uses to encrypt what it stores (data source passwords...).
      # Nobody needs to know it, it just has to be random and stay the same:
      # generated once on this VM (service below), read from a file. The
      # `$__file{...}` syntax keeps the key itself out of the Nix store.
      security.secret_key = "$__file{/var/lib/grafana-secret/secret_key}";
    };
    # Connect Grafana to Prometheus declaratively (no clicking).
    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "Prometheus";
          type = "prometheus";
          url = "http://localhost:9090"; # same VM
          isDefault = true;
        }
      ];
    };
  };

  # Generate Grafana's secret key once, if it doesn't exist yet. Runs before
  # Grafana at every start, but only creates the file the first time.
  systemd.services.grafana-secret-key = {
    description = "Generate Grafana's secret key (first start only)";
    wantedBy = [ "grafana.service" ];
    before = [ "grafana.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      key=/var/lib/grafana-secret/secret_key
      if [ ! -s "$key" ]; then
        install -d -m 0750 -o root -g grafana /var/lib/grafana-secret
        umask 077
        head -c 32 /dev/urandom | base64 > "$key"
        chown grafana:grafana "$key"
        chmod 0400 "$key"
      fi
    '';
  };

  # 80: Caddy. 3000: Grafana. 9090: Prometheus web page.
  # 9100: node_exporter (common.nix), for Prometheus.
  networking.firewall.allowedTCPPorts = [ 80 3000 9090 9100 ];

  system.stateVersion = "26.05";
}
