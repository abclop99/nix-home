{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = import ../nixpkgs-config.nix;
  };
in
{
  options.modules.ai.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable AI tool configuration.";
  };

  config = lib.mkIf config.modules.ai.enable {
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
