{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.modules.flake = {
    path = mkOption {
      type = types.str;
      example = "/home/user/.config/home-manager/private";
      description = ''
        Absolute path to the consumer flake that owns the Home Manager
        configuration. Must be absolute so generated commands work regardless
        of the current directory.
      '';
    };
    output = mkOption {
      type = types.str;
      example = "default";
      description = ''
        `homeConfigurations` attribute name to select from the consumer flake,
        without the `homeConfigurations.` prefix.
      '';
    };
  };
}
