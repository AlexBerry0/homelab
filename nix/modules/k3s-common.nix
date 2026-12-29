{pkgs, ...}: {
  imports = [./monitoring.nix];
  services.k3s.package = pkgs.k3s_1_36;
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };
  networking.firewall.interfaces.cni0.allowedTCPPorts = [9633];
  networking.firewall.extraCommands = ''
    iptables -I nixos-fw -i lan0 -s 10.0.0.10 -p tcp --dport 9633 -j nixos-fw-accept
  '';
  services.journald.upload = {
    enable = true;
    settings.Upload.URL = "http://10.0.0.1:19532";
  };
}
