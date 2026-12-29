{config, ...}: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base.nix
    ../../modules/k3s-common.nix
    ../../modules/k3s-server.nix
    ../../modules/break-glass.nix
    ../../modules/backups.nix
    ../../modules/longhorn.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  hardware.enableRedistributableFirmware = true;

  networking = {
    hostName = "yoga6";
    useNetworkd = true;
    useDHCP = false;
    interfaces.lan0.ipv4.addresses = [
      {
        address = "10.0.0.10";
        prefixLength = 24;
      }
    ];
    defaultGateway = {
      address = "10.0.0.1";
      interface = "lan0"; # required with networkd
    };
    nameservers = ["10.0.0.1"];
    firewall.interfaces.lan0.allowedTCPPorts = [22 80 443 6443];
    firewall.interfaces.cni0.allowedTCPPorts = [9100 10250];
    firewall.extraCommands = ''
      for ip in 10.0.0.12 10.0.0.13; do
        iptables -I nixos-fw -i lan0 -s $ip -p tcp --dport 9100 -j nixos-fw-accept
        iptables -I nixos-fw -i lan0 -s $ip -p tcp --dport 10250 -j nixos-fw-accept
        iptables -I nixos-fw -i lan0 -s $ip -p udp --dport 8472 -j nixos-fw-accept
      done
    '';
    wireless.enable = false;
  };

  # USB NIC names change with the port; pin adapter A to `lan0` by its MAC.
  systemd.network.links."10-lan0" = {
    matchConfig.MACAddress = "00:e0:4c:68:02:ba";
    linkConfig.Name = "lan0";
  };

  services.k3s.nodeIP = "10.0.0.10";
  services.k3s.nodeLabel = ["svccontroller.k3s.cattle.io/enablelb=true"];

  sops.secrets.k3s_token = {
    sopsFile = ../../secrets/k3s.yaml;
  };
  services.k3s.tokenFile = config.sops.secrets.k3s_token.path;

  # Laptop as a server: keep running with the lid shut, hold the battery at ~60%.
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };

  systemd.settings.Manager = {
    WatchdogDevice = "/dev/watchdog0";
    RuntimeWatchdogSec = "60s";
    RebootWatchdogSec = "5min";
  };
  boot.kernel.sysctl."kernel.sysrq" = 1;

  boot.kernelParams = ["processor.max_cstate=5"];
  systemd.network.networks."40-lan0".networkConfig.IgnoreCarrierLoss = true;
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", KERNEL=="BAT1", ACTION=="add|change", ATTR{charge_types}=="[[]Standard]*", ATTR{charge_types}="Long_Life"
  '';
  system.stateVersion = "26.05";
}
