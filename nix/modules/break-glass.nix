{config, ...}: {
  sops.secrets.root_password_hash = {
    sopsFile = ../secrets/breakglass.yaml;
    neededForUsers = true;
  };
  users.users.root.hashedPasswordFile = config.sops.secrets.root_password_hash.path;
}
