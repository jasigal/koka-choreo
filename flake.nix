{
  description = "A very basic flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
  };

  outputs = inputs: {
    packages = builtins.mapAttrs (system: pkgs: {
      koka = pkgs.koka;

      default = inputs.self.packages.${system}.koka;
    }) inputs.nixpkgs.legacyPackages;
  };
}
