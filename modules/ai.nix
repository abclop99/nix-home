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
  options.modules.ai = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable AI tool configuration.";
    };
    opencode-desktop.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the OpenCode desktop application.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.ai.enable {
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
    })
    (lib.mkIf (config.modules.ai.enable && config.modules.ai.opencode-desktop.enable) {
      home.packages = [ pkgs.opencode-desktop ];
    })
  ];
}
