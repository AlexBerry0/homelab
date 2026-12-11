{
  config,
  lib,
  pkgs,
  ...
}: {
  services.k3s = {
    enable = true;
    role = "server";
    disable = ["traefik"];
    clusterInit = true;
    gracefulNodeShutdown.enable = true;
  };
  systemd.services.k3s = lib.mkIf (config.services.k3s.nodeIP != null) {
    serviceConfig.ExecStartPre = pkgs.writeShellScript "k3s-wait-for-node-ip" ''
      for i in $(seq 300); do
         if ${pkgs.iproute2}/bin/ip -4 -o addr show | grep -q "inet ${config.services.k3s.nodeIP}/"; then
           exit 0
         fi
         echo "k3s: waiting for ${config.services.k3s.nodeIP} to appear ($i/300)"
         sleep 1
       done
       echo "k3s: ${config.services.k3s.nodeIP} never appeared after 300s"
       exit 1
    '';
  };
}
