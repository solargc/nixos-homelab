# homelab: the physical home server (Lenovo ThinkCentre M75q Tiny).
# Only what is specific to this machine; shared settings (SSH, admin user,
# nix settings, basic packages) come from modules/common.nix.
{ pkgs, ... }:

{
  imports = [
    # Shared by every machine of the lab.
    ../../modules/common.nix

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
  # The firewall is on by default; enabling sshd (common.nix) opens port 22.

  # --- Monitoring ------------------------------------------------------------
  # Glances: live system dashboard in the browser, http://homelab.fritz.box:61208
  # (LAN only: the FRITZ!Box doesn't forward anything from the internet).
  # No login: anyone on the home network can view the stats (read-only).
  services.glances = {
    enable = true;
    openFirewall = true;
  };

  # --- Nix store maintenance -------------------------------------------------
  # Delete old generations and unused store paths once a week. Host only: the
  # microVMs will use this machine's store.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # --- Disk health -----------------------------------------------------------
  # smartd watches the NVMe's SMART data and logs warnings to the journal
  # (`journalctl -u smartd`).
  services.smartd.enable = true;

  # --- Packages (on top of common.nix) ---------------------------------------
  environment.systemPackages = with pkgs; [
    smartmontools # smartctl: compare with the 2026-11-26 baseline
    lm_sensors    # sensors: CPU / NVMe temperatures
  ];

  # The NixOS release this machine was FIRST installed with. Used for stateful
  # defaults (database formats...). Never bump it, even when upgrading nixpkgs.
  system.stateVersion = "26.05";
}
