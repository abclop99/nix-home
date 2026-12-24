{
  config,
  lib,
  ...
}:
{
  options.modules.gpg.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable GPG configuration.";
  };

  config = lib.mkIf config.modules.gpg.enable {
    programs.gpg.enable = true;
  };
}
