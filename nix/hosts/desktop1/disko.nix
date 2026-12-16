{
  disko.devices = {
    disk = {
      main = {
        device = "/dev/disk/by-id/ata-SanDisk_SD7TB3Q-128G-1006_170114400507";
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              type = "EF00";
              size = "1G";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = ["umask=0077"];
              };
            };
            root = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
        };
      };
      media = {
        device = "/dev/disk/by-id/ata-ST31000528AS_5VPDD740";
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            data = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/srv/media";
                mountOptions = ["noatime" "nofail" "x-systemd.device-timeout=30s"];
              };
            };
          };
        };
      };
    };
  };
}
