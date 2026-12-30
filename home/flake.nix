{
  description = "Home Manager configuration of archie";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # Zellij only: updated independently of the main nixpkgs pin so a new
    # release (or a fix like #5942) can be picked up on its own schedule.
    nixpkgs-zellij.url = "github:nixos/nixpkgs/nixos-unstable";
    nix-index-database.url = "github:nix-community/nix-index-database";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-yazi-flavors.url = "github:aguirre-matteo/nix-yazi-flavors";

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    lan-mouse.url = "github:feschber/lan-mouse";

    opencode.url = "github:anomalyco/opencode/v2.6.0";
  };

  nixConfig = {
    extra-substituters = [ "https://lan-mouse.cachix.org/" ];
    extra-trusted-public-keys = [
      "lan-mouse.cachix.org-1:KlE2AEZUgkzNKM7BIzMQo8w9yJYqUpor1CAUNRY6OyM="
    ];
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-zellij,
      home-manager,
      nix-yazi-flavors,
      zen-browser,
      ...
    }@inputs:
    let
      mkConfig =
        { config, system }:
        let
          zellijPkgs = import nixpkgs-zellij { inherit system; };
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            overlays = [
              nix-yazi-flavors.overlay
              (_final: _prev: { zellij = zellijPkgs.zellij; })
            ];
          };

          extraSpecialArgs = { inherit inputs; };
          modules = [
            inputs.nix-index-database.homeModules.nix-index
            zen-browser.homeModules.beta
            ./configs/${config}.nix
            ./modules/yazi.nix
            ./modules/core-cli.nix
            ./modules/core-gui.nix
            ./modules/fw-dev.nix
            ./modules/lan-mouse.nix
            ./modules/nix-tools.nix
            ./modules/opencode.nix
            ./modules/chezmoi.nix
          ];
        };
    in
    {
      homeConfigurations = {
        framework = mkConfig {
          config = "framework";
          system = "x86_64-linux";
        };

        xps = mkConfig {
          config = "xps";
          system = "x86_64-linux";
        };

        cubed = mkConfig {
          config = "cubed";
          system = "x86_64-linux";
        };
      };

    };

}
