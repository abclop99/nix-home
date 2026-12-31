{
  description = "Reusable Home Manager configuration modules";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Upstream has no release after 0.5.1; the eww brightness script
    # (`files/eww/scripts/get-brightness`) needs `--percentage` from master.
    brightnessctl = {
      url = "github:Hummer12007/brightnessctl/master";
      flake = false;
    };

    # Personal fork of hyprscratch adding special-workspace handling. The
    # url pins a tag, not a branch: as long as the tag is kept, the branch
    # can be rebased or force-pushed without losing the locked commit.
    # Bump by tagging a new commit, changing the tag here, then
    # `nix flake update hyprscratch`.
    #
    # follows: build the fork against this config's nixpkgs instead of a
    # separate locked copy that would update independently.
    hyprscratch = {
      url = "github:abclop99/hyprscratch/hm-2026-12-09";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin = {
      url = "github:catppuccin/nix/v26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Mode 2031 light/dark detection has no Helix release yet
    # (helix-editor/helix#16614); pin master until it ships.
    # Leave nixpkgs unfollowed: this pin's tree-sitter-perl grammar fails to
    # build on glibc 2.44 (helix-editor/helix#16347).
    helix = {
      url = "github:helix-editor/helix/ffcec2edeb996a0169ca50e5d3e707cf1a1fb4b4";
    };

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      catppuccin,
      ...
    }:
    let
      mkPkgs =
        nixpkgsInput: system:
        import nixpkgsInput {
          inherit system;
          config = import ./nixpkgs-config.nix;
          overlays = [
            inputs.nur.overlays.default
            (import ./overlays/brightnessctl.nix {
              src = inputs.brightnessctl;
            })
          ];
        };

      # Build a home configuration from the shared modules. Consumers provide
      # extra modules for machine values/options, including the required
      # `home.username`, `home.homeDirectory`, `home.stateVersion`,
      # `modules.flake.path`, and `modules.flake.output` options, while this
      # function keeps nixpkgs config, overlays, both package sets, catppuccin,
      # and flake inputs in one place.
      mkHome =
        {
          system ? "x86_64-linux",
          modules ? [ ],
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = mkPkgs nixpkgs system;
          extraSpecialArgs = {
            inherit inputs;
            pkgsUnstable = mkPkgs inputs.nixpkgs-unstable system;
          };
          modules = [
            ./home.nix
            "${catppuccin}/modules/home-manager"
          ]
          ++ modules;
        };
    in
    {
      lib = {
        inherit mkHome;
      };

      homeConfigurations.default = mkHome {
        modules = [ ./standalone.nix ];
      };
    };
}
