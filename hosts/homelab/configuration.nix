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

  # --- ZFS -------------------------------------------------------------------
  # The pool and datasets themselves are declared in disk-config.nix.
  boot.supportedFilesystems = [ "zfs" ];
  # Required by ZFS: a random ID for this machine (8 hex digits). Not secret.
  networking.hostId = "ff18b979";
  # Don't force-import the pool at boot if it looks used by another machine.
  boot.zfs.forceImportRoot = false;
  # Cap ZFS's RAM cache (ARC) at 2 GiB, so it doesn't compete with the VMs.
  boot.kernelParams = [ "zfs.zfs_arc_max=2147483648" ];
  # Read everything once a month and check the checksums.
  services.zfs.autoScrub.enable = true;

  # --- Memory ----------------------------------------------------------------
  # Compressed swap in RAM (zram): a cushion before the kernel starts killing
  # processes (possibly a whole VM) when memory runs out. No disk partition.
  # Defaults: zstd compression, up to 50% of RAM.
  zramSwap.enable = true;

  # --- Network ---------------------------------------------------------------
  networking.hostName = "homelab";
  # Wired Ethernet through the repeater's LAN port, address via DHCP.
  # The firewall is on by default; enabling sshd (common.nix) opens port 22.

  # Wake-on-LAN: the network card stays powered while the machine is off and
  # boots it on a "magic packet" (FRITZ!Box: Home Network → Network → Start
  # computer). Also needs Wake on LAN enabled in the BIOS.
  # Policy left at its default: [ "magic" ] (only a magic packet wakes it).
  networking.interfaces.enp2s0f1.wakeOnLan.enable = true;

  # systemd-networkd manages the network (instead of the default scripted
  # networking with dhcpcd): it also handles the bridge for the microVMs.
  networking.useNetworkd = true;
  networking.useDHCP = false; # no automatic DHCP on every card: only this one
  networking.interfaces.enp2s0f1.useDHCP = true;
  # NixOS turns networking.interfaces.enp2s0f1 into the networkd unit
  # "40-enp2s0f1"; we add one setting to it: identify by MAC address, so the
  # FRITZ!Box recognises the machine and keeps its fixed 192.168.178.102.
  systemd.network.networks."40-enp2s0f1".dhcpV4Config.ClientIdentifier = "mac";

  # --- microVMs --------------------------------------------------------------
  # VM network 10.0.0.0/24 (routed + NAT):
  #
  #   cosmotron 10.0.0.2 ── tap vm-cosmotron ── bridge "microvm" 10.0.0.1 ── NAT ── enp2s0f1 ── home
  #
  # The bridge is a virtual switch on homelab; every VM's tap plugs into it.
  systemd.network.netdevs."20-microvm".netdevConfig = {
    Kind = "bridge";
    Name = "microvm";
  };
  systemd.network.networks."20-microvm" = {
    matchConfig.Name = "microvm";
    address = [ "10.0.0.1/24" ];
  };
  # Plug each VM's tap device (vm-*) into the bridge.
  systemd.network.networks."21-microvm-taps" = {
    matchConfig.Name = "vm-*";
    networkConfig.Bridge = "microvm";
  };
  # node_exporter (common.nix): reachable from the VM network only (cosmotron's
  # Prometheus), not from the home network.
  networking.firewall.interfaces.microvm.allowedTCPPorts = [ 9100 ];

  # Forward + masquerade: VM traffic leaves with homelab's address.
  networking.nat = {
    enable = true;
    internalInterfaces = [ "microvm" ];
    externalInterface = "enp2s0f1";
  };

  # The VMs themselves. Each one runs as a systemd service: microvm@<name>.
  microvm.vms.cosmotron = {
    config = import ../cosmotron/configuration.nix;
    autostart = true; # start at boot
  };
  microvm.vms.telechou = {
    config = import ../telechou/configuration.nix;
    autostart = true;
  };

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
