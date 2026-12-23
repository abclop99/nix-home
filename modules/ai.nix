{ pkgs, inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = import ../nixpkgs-config.nix;
  };
in
{

  config = {
    home.packages = with pkgs; [
      opencode-desktop # Desktop frontend for OpenCode
    ];

    programs = {
      opencode = {
        enable = true;
        package = pkgs-unstable.opencode;
        extraPackages = with pkgs; [
          uv
        ];

        enableMcpIntegration = true;
      };

      mcp = {
        enable = true;
      };
    };
  };
}
