{config, ...}: {
  sops.secrets.gatus_env = {
    sopsFile = ../secrets/gatus.yaml;
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [8085];
  networking.firewall.extraInputRules = ''
    iifname "lan0" ip saddr 10.0.0.10 tcp dport 8085 accept
  '';

  services.gatus = {
    enable = true;
    openFirewall = false;
    environmentFile = config.sops.secrets.gatus_env.path;
    settings = {
      web.port = 8085;
      alerting.ntfy = {
        url = "https://ntfy.sh";
        topic = "\${GATUS_NTFY_TOPIC}";
        priority = 4;
        default-alert = {
          failure-threshold = 3;
          success-threshold = 2;
          send-on-resolved = true;
        };
      };
      endpoints = [
        {
          name = "k3s-api";
          group = "cluster";
          url = "tcp://10.0.0.10:6443";
          interval = "1m";
          conditions = ["[CONNECTED] == true"];
          alerts = [{type = "ntfy";}];
        }
        {
          name = "traefik-https";
          group = "cluster";
          url = "https://flat.home.alex-berry.net";
          interval = "1m";
          conditions = ["[STATUS] == 200" "[CERTIFICATE_EXPIRATION] > 336h"];
          alerts = [{type = "ntfy";}];
        }
        {
          name = "desktop1-ssh";
          group = "nodes";
          url = "tcp://10.0.0.12:22";
          interval = "1m";
          conditions = ["[CONNECTED] == true"];
          alerts = [{type = "ntfy";}];
        }
        {
          name = "desktop2-ssh";
          group = "nodes";
          url = "tcp://10.0.0.13:22";
          interval = "1m";
          conditions = ["[CONNECTED] == true"];
          alerts = [{type = "ntfy";}];
        }
        {
          name = "mealie-public";
          group = "edge";
          url = "https://mealie.alex-berry.net/api/app/about";
          interval = "2m";
          conditions = ["[STATUS] == 200" "[CERTIFICATE_EXPIRATION] > 168h"];
          alerts = [{type = "ntfy";}];
        }
        {
          name = "internet-dns";
          group = "edge";
          url = "1.1.1.1";
          interval = "1m";
          dns = {
            query-name = "alex-berry.net";
            query-type = "A";
          };
          conditions = ["[DNS_RCODE] == NOERROR"];
          alerts = [{type = "ntfy";}];
        }
      ];
    };
  };
}
