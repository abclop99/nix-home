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
        Path to the consumer flake that owns the Home Manager configuration.
      '';
    };
    output = mkOption {
      type = types.str;
      example = "default";
      description = ''
        `homeConfigurations` output attribute of the consumer flake.
      '';
    };
  };
}
