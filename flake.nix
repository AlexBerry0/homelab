{
  description = "Homelab Cluster Infrastructure";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    disko.url = "github:nix-community/disko/v1.13.0";
    disko.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    disko,
    ...
  }: {
    nixosConfigurations = {
      sandbox = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          ./nix/hosts/sandbox/default.nix
        ];
      };
      yoga6 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          disko.nixosModules.disko
          ./nix/hosts/yoga6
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
