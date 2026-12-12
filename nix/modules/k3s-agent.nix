{config, ...}: {
  imports = [./k3s-node-ip-guard.nix];
  services.k3s = {
    enable = true;
    role = "agent";
    serverAddr = "https://10.0.0.10:6443";
    tokenFile = config.sops.secrets.k3s_token.path;
    gracefulNodeShutdown.enable = true;
  };
  sops = {
    defaultSopsFile = ../secrets/k3s.yaml;
    age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
    secrets.k3s_token = {};
  };
}
