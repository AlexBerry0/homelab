{
  config,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base.nix
    ../../modules/monitoring.nix
    ../../modules/break-glass.nix
    ../../modules/gateway-watchdog.nix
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
          address = "10.0.0.1";
          prefixLength = 24;
        }
      ];
      wan0.useDHCP = true;
    };
    nameservers = ["1.1.1.1" "1.0.0.1"];
    nftables.enable = true;
    firewall = {
      filterForward = true;
      logRefusedConnections = true;
      interfaces = {
        lan0.allowedTCPPorts = [22 53];
        lan0.allowedUDPPorts = [53 67];
        wan0.allowedUDPPorts = [41641];
        tailscale0.allowedTCPPorts = [22];
      };
      extraInputRules = ''
        iifname "lan0" ip saddr 10.0.0.10 tcp dport { 9100, 9633 } accept
        iifname "lan0" ip saddr { 10.0.0.10, 10.0.0.12, 10.0.0.13 } tcp dport { 8000, 19532 } accept
      '';
      extraForwardRules = ''
        iifname "tailscale0" oifname "lan0" ip daddr 10.0.0.0/24 accept
        iifname "lan0" oifname "wan0" ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } drop
        iifname "wan0" oifname "lan0" ip daddr 10.0.0.10 meta l4proto { tcp, udp } th dport 53 accept
        iifname "wan0" oifname "lan0" ip daddr 10.0.0.10 tcp dport 25565 accept
        iifname "wan0" oifname "lan0" ip daddr 10.0.0.10 udp dport 19132 accept
        iifname "wan0" oifname "lan0" ip daddr 10.0.0.10 tcp dport 19132 accept
      '';
    };
    nftables.tables.flat-door = {
      family = "ip";
      content = ''
        chain prerouting {
          type nat hook prerouting priority dstnat; policy accept;
          iifname "wan0" ip daddr 10.0.0.10 tcp dport 443 dnat to 10.0.0.10:9443
        }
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
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = false;
    settings = {
      interface = "lan0";
      bind-dynamic = true;
      dhcp-range = "10.0.0.100,10.0.0.200,12h";
      dhcp-option = ["option:router,10.0.0.1" "option:dns-server,10.0.0.1"];
      server = ["1.1.1.1" "1.0.0.1"];
      no-resolv = true;
      domain-needed = true;
      bogus-priv = true;
    };
  };
  services.prometheus.exporters.node = {
    enable = true;
    port = 9100;
    enabledCollectors = ["systemd"];
    extraFlags = [
      "--collector.systemd.unit-include=(dnsmasq|tailscaled|sshd|systemd-networkd|smartd|prometheus-smartctl-exporter|prometheus-node-exporter|gatus|restic-rest-server|systemd-journal-remote)\\.service"
    ];
    openFirewall = false;
  };
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "server";
    openFirewall = false;
    extraSetFlags = ["--advertise-routes=10.0.0.0/24"];
  };

  services.journald.remote = {
    enable = true;
    port = 19532;
    settings.Remote = {
      MaxUse = "5G";
      KeepFree = "20G";
    };
  };

  sops.secrets.restic_htpasswd = {
    sopsFile = ../../secrets/restic-server.yaml;
    owner = "restic";
    group = "restic";
    mode = "0400";
  };

  services.restic.server = {
    enable = true;
    dataDir = "/var/lib/restic-server";
    listenAddress = "8000";
    appendOnly = true;
    privateRepos = true;
    htpasswd-file = config.sops.secrets.restic_htpasswd.path;
    prometheus = true;
    extraFlags = ["--prometheus-no-auth"];
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
  };

  environment.systemPackages = [pkgs.wakeonlan];

  system.stateVersion = "26.11";
}
