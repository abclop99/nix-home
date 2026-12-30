{ config, lib, ... }:
{
  options.modules.syncthingtray.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable the Syncthing tray when Syncthing is enabled.";
  };

  config = lib.mkIf (config.modules.syncthingtray.enable && config.services.syncthing.enable) {
    services.syncthing.tray.enable = lib.mkDefault true;
  };
}
