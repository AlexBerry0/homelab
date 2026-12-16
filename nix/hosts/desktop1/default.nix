{...}: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base.nix
    ../../modules/k3s-agent.nix
    ../../modules/break-glass.nix
    ../../modules/backups.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  hardware.enableRedistributableFirmware = true;

  networking = {
    hostName = "desktop1";
    useNetworkd = true;
    useDHCP = false;
    interfaces.lan0.ipv4.addresses = [
      {
        address = "10.0.0.12";
        prefixLength = 24;
      }
    ];
    defaultGateway = {
      address = "10.0.0.1";
      interface = "lan0"; # required with networkd
    };
    nameservers = ["10.0.0.1"];
    firewall.interfaces.lan0.allowedTCPPorts = [22 10250];
    firewall.interfaces.lan0.allowedUDPPorts = [8472];
    firewall.interfaces.cni0.allowedTCPPorts = [9100];
    firewall.extraCommands = "iptables -I nixos-fw -i lan0 -s 10.0.0.10 -p tcp --dport 9100 -j nixos-fw-accept";
    wireless.enable = false;
  };

  # Built-in NIC; pinned by MAC so every host uses the same lan0 pattern.
  systemd.network.links."10-lan0" = {
    matchConfig.MACAddress = "dc:4a:3e:7f:b8:6c";
    linkConfig.Name = "lan0";
  };

  services.k3s.nodeIP = "10.0.0.12";
  # The linuxserver containers run as UID/GID 1000, and the new filesystem's root is root:root
  systemd.tmpfiles.rules = ["d /srv/media 0775 1000 1000 -"];
  systemd.network.networks."40-lan0".networkConfig.IgnoreCarrierLoss = true;
  system.stateVersion = "26.05";
}
