{pkgs, ...}: {
  boot.loader.systemd-boot.configurationLimit = 10;

  nix = {
    settings = {
      experimental-features = ["nix-command" "flakes"];
      # Lets `nixos-rebuild --target-host devops@…` copy unsigned paths (root is trusted by default).
      trusted-users = ["@wheel"];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
    optimise.automatic = true;
  };

  services.openssh = {
    enable = true;
    # Defaults to true, which opens 22 on every interface; each host opens it on purpose instead.
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  users.mutableUsers = false;
  users.users.devops = {
    isNormalUser = true;
    extraGroups = ["wheel"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPg2RDPI3wzU7thDrxd5B9SeJKFdKWo3xJkPFaLmTeIF"
    ];
  };
  security.sudo.wheelNeedsPassword = false;

  time.timeZone = "Pacific/Auckland";

  environment.systemPackages = with pkgs; [
    vim
    git
    curl
    htop
    dig
    ethtool
    lsof
  ];
}
