{...}: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base.nix
    ../../modules/k3s-common.nix
    ../../modules/k3s-agent.nix
    ../../modules/break-glass.nix
    ../../modules/backups.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  hardware.enableRedistributableFirmware = true;

  networking = {
    hostName = "desktop2";
    useNetworkd = true;
    useDHCP = false;
    interfaces.lan0.ipv4.addresses = [
      {
        address = "10.0.0.13";
        prefixLength = 24;
      }
    ];
    defaultGateway = {
      address = "10.0.0.1";
      interface = "lan0"; # required with networkd
    };
    nameservers = ["10.0.0.1"];
    firewall.interfaces.lan0.allowedTCPPorts = [22];
    firewall.interfaces.cni0.allowedTCPPorts = [9100 10250];
    firewall.extraCommands = ''
      for ip in 10.0.0.10 10.0.0.12; do
        iptables -I nixos-fw -i lan0 -s $ip -p tcp --dport 9100 -j nixos-fw-accept
        iptables -I nixos-fw -i lan0 -s $ip -p tcp --dport 10250 -j nixos-fw-accept
        iptables -I nixos-fw -i lan0 -s $ip -p udp --dport 8472 -j nixos-fw-accept
      done
    '';
    wireless.enable = false;
  };

  # Built-in NIC; pinned by MAC so every host uses the same lan0 pattern.
  systemd.network.links."10-lan0" = {
    matchConfig.MACAddress = "ec:b1:d7:58:28:51";
    linkConfig = {
      Name = "lan0";
      WakeOnLan = "magic";
    };
  };

  services.k3s.extraFlags = ["--node-taint=homelab/wol=true:NoSchedule"];
  services.k3s.nodeIP = "10.0.0.13";
  systemd.network.networks."40-lan0".networkConfig.IgnoreCarrierLoss = true;
  system.stateVersion = "26.11";
}
