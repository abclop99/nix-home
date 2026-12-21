{
  description = "abclop99 home-manager configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # hyprscratch's special-workspace handling (finding a pad by its
    # workspace rather than a window title) is a fork commit that is not
    # in nixpkgs yet. The url names a tag rather than a branch: a branch
    # ref moves under `nix flake update` and with the weekly auto-upgrade,
    # while a tag holds one commit and keeps it reachable across rebases
    # and force-pushes. Bump by tagging a new commit and changing the tag
    # here, then `nix flake update hyprscratch`.
    #
    # follows: without it the input brings its own nixpkgs (whatever
    # nixos-unstable pointed at when it was last built), so the fork's
    # build inputs would come from a nixpkgs the rest of the config does
    # not use, and a weekly auto-upgrade would move it unasked.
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
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = import ./nixpkgs-config.nix;
        overlays = [ inputs.nur.overlays.default ];
      };
    in
    {
      homeConfigurations.abclop99 = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = { inherit inputs; };
        modules = [
          ./home.nix
          "${catppuccin}/modules/home-manager"
        ];
      };
    };
}
