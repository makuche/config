# System configuration file for my macOS system, handling
# - Installaion of system packages (nixpkgs and nix-darwin)
# - Define user environments configs, dotfiles etc. (home-manager)
# - Integrates Homebrew for macOS specific software (nix-homebrew)
{
  description = "System flake configuration file for multiple machines";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Pinned nixpkgs for slow-to-build unfree packages (terraform).
    # Bump explicitly with: nix flake update nixpkgs-terraform
    nixpkgs-terraform.url = "github:NixOS/nixpkgs/ac055f38c798b0d87695240c7b761b82fc7e5bc2";

    # Pinned nixpkgs for dotnet SDKs (builds from source on unstable).
    # Bump explicitly with: nix flake update nixpkgs-dotnet
    nixpkgs-dotnet.url = "github:NixOS/nixpkgs/aa290c9891fa4ebe88f8889e59633d20cc06a5f2";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # homebrew integration
    nix-homebrew = {
      url = "github:zhaofengli-wip/nix-homebrew";
    };
    # nix-homebrew lags behind and pins brew 7.0.11, which can't read current
    # homebrew-core (manifest_sha256 needs >= 7.0.14). Keep version below in sync.
    brew-src = {
      url = "github:Homebrew/brew/7.0.16";
      flake = false;
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    nikitabobko-tap = {
      url = "github:nikitabobko/homebrew-tap";
      flake = false;
    };
    digitecgalaxus-tap = {
      url = "github:digitecgalaxus/homebrew-dg";
      flake = false;
    };
    opencode-tap = {
      url = "github:anomalyco/homebrew-tap";
      flake = false;
    };
    clawkwork-tap = {
      url = "github:clawkwork/homebrew-tap";
      flake = false;
    };

    # Extra user data. Bump with: nix flake update extras
    extras = {
      url = "git+ssh://git@github.com/makuche/_config";
      flake = false;
    };
  };
  outputs = inputs @ {
    self,
    nix-darwin,
    home-manager,
    nix-homebrew,
    brew-src,
    homebrew-core,
    homebrew-cask,
    nikitabobko-tap,
    digitecgalaxus-tap,
    opencode-tap,
    clawkwork-tap,
    nixpkgs-terraform,
    nixpkgs-dotnet,
    extras,
    ...
  }: let
    mkHost = name: extraTaps:
      nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        modules = [
          ./common/darwin/default.nix
          ./hosts/${name}/configuration.nix
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = {inherit nixpkgs-terraform nixpkgs-dotnet extras;};
            home-manager.users.manuel = import ./hosts/${name}/home.nix;
          }

          nix-homebrew.darwinModules.nix-homebrew
          {
            nix-homebrew = {
              enable = true;
              enableRosetta = true;
              user = "manuel";
              package =
                brew-src
                // {
                  name = "brew-7.0.16";
                  version = "7.0.16";
                };
              taps =
                {
                  "homebrew/homebrew-core" = homebrew-core;
                  "homebrew/homebrew-cask" = homebrew-cask;
                  "nikitabobko/homebrew-tap" = nikitabobko-tap;
                  "anomalyco/homebrew-tap" = opencode-tap;
                  "clawkwork/homebrew-tap" = clawkwork-tap;
                }
                // extraTaps;
              mutableTaps = false;
            };
          }
        ];
      };

    mkNixos = name:
      inputs.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          ./common/nixos/default.nix
          ./hosts/${name}/configuration.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = {inherit nixpkgs-terraform nixpkgs-dotnet extras;};
            home-manager.users.manuel = import ./hosts/${name}/home.nix;
          }
        ];
      };
  in {
    darwinConfigurations."atlas" = mkHost "atlas" {};
    darwinConfigurations."cosmos" = mkHost "cosmos" {"digitecgalaxus/homebrew-dg" = digitecgalaxus-tap;};

    # Linux machine inside OrbStack on cosmos
    nixosConfigurations."dev" = mkNixos "dev";
  };
}
