{pkgs, ...}: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base.nix
    ../../modules/break-glass.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.blacklistedKernelModules = ["ath10k_pci"];
  hardware.enableRedistributableFirmware = true;

  networking = {
    hostName = "gateway";
    useNetworkd = true;
    useDHCP = false;
    interfaces = {
      lan0.ipv4.addresses = [
        {
          address = "10.0.0.2";
          prefixLength = 24;
        }
      ];
      wan0.useDHCP = true;
    };
    defaultGateway = {
      address = "10.0.0.1";
      interface = "lan0"; # required with networkd
    };
    nameservers = ["10.0.0.1"];
    nftables.enable = true;
    firewall = {
      filterForward = true;
      logRefusedConnections = true;
      interfaces = {
        lan0.allowedTCPPorts = [22];
        tailscale0.allowedTCPPorts = [22];
      };
      extraForwardRules = ''
        iifname "tailscale0" oifname "lan0" ip daddr 10.0.0.0/24 accept
      '';
    };
    nat = {
      enable = true;
      internalInterfaces = ["lan0"];
      externalInterface = "wan0";
    };
    wireless.enable = false;
  };

  systemd.network = {
    links = {
      "10-lan0" = {
        matchConfig.MACAddress = "c0:18:50:93:2b:69";
        linkConfig = {
          Name = "lan0";
          WakeOnLan = "magic";
        };
      };
      "20-wan0" = {
        matchConfig.MACAddress = "00:e0:4c:68:02:a0";
        linkConfig.Name = "wan0";
      };
    };
    networks."40-lan0".networkConfig.IgnoreCarrierLoss = true;
    networks."40-wan0".linkConfig.RequiredForOnline = "no";
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0bda", ATTR{idProduct}=="8153", TEST=="power/control", ATTR{power/control}="on"
  '';

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "server";
    extraSetFlags = ["--advertise-routes=10.0.0.0/24"];
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
  };

  environment.systemPackages = [pkgs.wakeonlan];

  system.stateVersion = "26.11";
}
