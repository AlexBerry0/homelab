{config, ...}: {
  imports = [./k3s-node-ip-guard.nix];
  services.k3s = {
    enable = true;
    role = "server";
    disable = ["traefik"];
    clusterInit = true;
    gracefulNodeShutdown.enable = true;
    extraFlags = ["--kube-controller-manager-arg=terminated-pod-gc-threshold=10"];
  };
}
