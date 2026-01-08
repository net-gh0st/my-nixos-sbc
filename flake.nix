{
  description = "A very basic flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-25.11";
  };

  outputs = { self, nixpkgs }: {
    nixosConfigurations.orangepi03 = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./hosts/orangepi/default.nix
        ./hosts/orangepi/hardware.nix
#        {
#          nixpkgs.buildPlatform = "x86_64-linux";
#          nixpkgs.hostPlatform = "aarch64-linux";
#        }
      ];
    };
  };
}
