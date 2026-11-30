# Settings shared by every machine of the lab: the physical server (homelab)
# and, later, its microVMs (cosmotron, telechou).
# Import it from each host's configuration.nix.
{ config, pkgs, ... }:

{
  # --- SSH -------------------------------------------------------------------
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;       # keys only...
      KbdInteractiveAuthentication = false; # ...no password prompt either
      PermitRootLogin = "no";               # log in as `admin`, then sudo
    };
  };

  # --- Users -----------------------------------------------------------------
  users.users.admin = {
    isNormalUser = true;
    extraGroups = [ "wheel" ]; # wheel = allowed to use sudo
    openssh.authorizedKeys.keys = [
      # Dedicated homelab key (~/.ssh/id_ed25519_homelab.pub on the laptop).
      # If you reuse this repo: replace it with YOUR public key.
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOn2HDmND4J1cwZ7ZuPWBIEdx8Bf19vRYP8UIxQQSTIZ homelab"
    ];
  };

  # Remote deploys (`nixos-rebuild --target-host ... --sudo`) run sudo over
  # SSH without a terminal, so sudo cannot ask for a password.
  # Trade-off: whoever holds the admin SSH key is effectively root.
  security.sudo.wheelNeedsPassword = false;

  # Each machine greets with its own name (string interpolation: ${...}).
  users.motd = "Welcome to ${config.networking.hostName}. This system is managed by Nix: changes made by hand will be lost.";

  # --- Nix itself ------------------------------------------------------------
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    # The laptop builds and copies unsigned store paths; only trusted users
    # may send those.
    trusted-users = [ "root" "admin" ];
  };

  # --- Metrics ---------------------------------------------------------------
  # node_exporter publishes this machine's CPU, RAM, disk, network... on port
  # 9100 (http://<machine>:9100/metrics). Prometheus on cosmotron collects it.
  # The port is opened per host, only where cosmotron needs to reach it.
  services.prometheus.exporters.node.enable = true;

  # --- Packages --------------------------------------------------------------
  # Basic tools everywhere; hosts add their own on top (lists are merged).
  environment.systemPackages = with pkgs; [
    vim
    git
    htop
    tree
  ];
}
