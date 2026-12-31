{
  config,
  lib,
  pkgs,
  pkgsUnstable,
  ...
}:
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
          enable = lib.mkDefault true;
          package = pkgsUnstable.opencode;
          extraPackages = with pkgs; [
            uv
          ];

          enableMcpIntegration = lib.mkDefault true;
        };

        mcp = {
          enable = lib.mkDefault true;
        };
      };
    })
    (lib.mkIf (config.modules.ai.enable && config.modules.ai.opencode-desktop.enable) {
      home.packages = [ pkgs.opencode-desktop ];
    })
  ];
}
