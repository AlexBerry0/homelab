{
  description = "Homelab Cluster Infrastructure";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
  };

  outputs = {
    self,
    nixpkgs,
    ...
  }: {
    nixosConfigurations = {
      sandbox = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          ./nix/hosts/sandbox/default.nix
        ];
      };
    };
    devShells = nixpkgs.lib.genAttrs ["aarch64-darwin" "x86_64-linux"] (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      default = pkgs.mkShellNoCC {
        packages = [
          pkgs.kubectl
          pkgs.kustomize
          pkgs.kustomize-sops
          pkgs.kubeconform
          pkgs.kubernetes-helm
          pkgs.argocd
          pkgs.sops
          pkgs.age
          pkgs.just
          pkgs.alejandra
          pkgs.gitleaks
          pkgs.nixos-anywhere
        ];
      };
    });
  };
}
