{
  description = "Homelab Cluster Infrastructure";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    disko.url = "github:nix-community/disko/v1.13.0";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    disko,
    sops-nix,
    ...
  }: {
    nixosConfigurations = {
      yoga6 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          disko.nixosModules.disko
          sops-nix.nixosModules.sops
          ./nix/hosts/yoga6
        ];
      };
      desktop1 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          sops-nix.nixosModules.sops
          disko.nixosModules.disko
          ./nix/hosts/desktop1
        ];
      };
      desktop2 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          sops-nix.nixosModules.sops
          disko.nixosModules.disko
          ./nix/hosts/desktop2
        ];
      };
      gateway = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          sops-nix.nixosModules.sops
          disko.nixosModules.disko
          ./nix/hosts/gateway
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
          pkgs.yq-go
        ];
      };
    });
  };
}
