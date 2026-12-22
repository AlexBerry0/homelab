{pkgs, ...}: {
  services.smartd = {
    enable = true;
    autodetect = true;
  };
  environment.systemPackages = [pkgs.smartmontools];
  services.udev.extraRules = ''
    SUBSYSTEM=="nvme", KERNEL=="nvme[0-9]*", GROUP="disk"
  '';
  services.prometheus.exporters.smartctl = {
    enable = true;
    port = 9633;
    openFirewall = false;
  };
}
