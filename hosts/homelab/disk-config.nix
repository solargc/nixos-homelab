# Disk layout, read by disko.
#
# nixos-anywhere uses this file to WIPE and partition the disk during install.
# Afterwards NixOS generates the mounts (`fileSystems`) from it.
#
# Layout (UEFI, GPT) on the internal NVMe:
#   partition 1   1G    vfat  -> /boot   (EFI System Partition, systemd-boot)
#   partition 2   rest  ext4  -> /
{
  disko.devices.disk.main = {
    type = "disk";
    # The only NVMe slot in the machine. This name is only used at install
    # time: after that, partitions are mounted by their GPT labels
    # (/dev/disk/by-partlabel/disk-main-*), so the device name no longer
    # matters. (A /dev/disk/by-id/... path would contain the disk's serial
    # number, which we keep out of this public repo.)
    device = "/dev/nvme0n1";

    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G"; # room for several kernels (see configurationLimit)
          type = "EF00"; # GPT type code for an EFI System Partition
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ]; # only root can read /boot
          };
        };
        root = {
          size = "100%"; # everything that is left
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
