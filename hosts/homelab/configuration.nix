# homelab: the physical home server (Lenovo ThinkCentre M75q Tiny).
# Deliberately small: boot, network, SSH, one admin user. Services come later.
{ pkgs, ... }:

{
  imports = [
    # Generated on the real machine at install time (kernel modules, CPU type,
    # microcode). Never written by hand.
    ./hardware-configuration.nix

    # Disk layout, read by disko: partitions at install, mounts afterwards.
    ./disk-config.nix
  ];

  # --- Boot ------------------------------------------------------------------
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Keep at most 10 generations in the boot menu, so old kernels don't fill
  # the small /boot partition.
  boot.loader.systemd-boot.configurationLimit = 10;

  # --- Hardware --------------------------------------------------------------
  # Firmware blobs that may be redistributed: AMD CPU microcode updates,
  # and the Realtek Wi-Fi firmware that was missing on the live ISO.
  hardware.enableRedistributableFirmware = true;

  # --- Memory ----------------------------------------------------------------
  # Compressed swap in RAM (zram): a cushion before the kernel starts killing
  # processes (possibly a whole VM) when memory runs out. No disk partition.
  # Defaults: zstd compression, up to 50% of RAM.
  zramSwap.enable = true;

  # --- Network ---------------------------------------------------------------
  networking.hostName = "homelab";
  # Wired Ethernet through the repeater's LAN port, address via DHCP (default).
  # The firewall is on by default; enabling sshd opens port 22.

  # --- SSH -------------------------------------------------------------------
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;       # keys only...
      KbdInteractiveAuthentication = false; # ...no password prompt either
      PermitRootLogin = "no";               # log in as `admin`, then sudo
    };
  };

  # --- Monitoring ------------------------------------------------------------
  # Glances: live system dashboard in the browser, http://homelab.fritz.box:61208
  # (LAN only: the FRITZ!Box doesn't forward anything from the internet).
  # No login: anyone on the home network can view the stats (read-only).
  services.glances = {
    enable = true;
    openFirewall = true;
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

  users.motd = "Welcome to homelab. This system is managed by Nix: changes made by hand will be lost.";

  # --- Nix itself ------------------------------------------------------------
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    # The laptop builds and copies unsigned store paths; only trusted users
    # may send those.
    trusted-users = [ "root" "admin" ];
  };

  # Delete old generations and unused store paths once a week.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # --- Disk health -----------------------------------------------------------
  # smartd watches the NVMe's SMART data and logs warnings to the journal
  # (`journalctl -u smartd`).
  services.smartd.enable = true;

  # --- Packages --------------------------------------------------------------
  environment.systemPackages = with pkgs; [
    vim
    git
    htop
    tree
    smartmontools # smartctl: compare with the 2026-11-26 baseline
    lm_sensors    # sensors: CPU / NVMe temperatures
  ];

  # The NixOS release this machine was FIRST installed with. Used for stateful
  # defaults (database formats...). Never bump it, even when upgrading nixpkgs.
  system.stateVersion = "26.05";
}
