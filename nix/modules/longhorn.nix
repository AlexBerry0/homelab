{
  config,
  pkgs,
  ...
}: {
  services.openiscsi = {
    enable = true;
    name = "iqn.2016-04.com.open-iscsi:${config.networking.hostName}";
  };

  environment.systemPackages = with pkgs; [
    openiscsi
    util-linux
    e2fsprogs
    curl
    bash
    gawk
    nfs-utils
  ];

  systemd.tmpfiles.rules = [
    "d /var/lib/longhorn 0755 root root -"
    "L+ /usr/local/bin - - - - /run/current-system/sw/bin"
  ];
}
