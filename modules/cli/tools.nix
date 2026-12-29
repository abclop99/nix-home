{ config, lib, pkgs, ... }:
{
  options.modules = {
    uutils-coreutils-noprefix.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable uutils coreutils with unprefixed utility names.";
    };
    trashy.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the trashy trash manager.";
    };
    usbutils.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable USB utilities such as lsusb.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.uutils-coreutils-noprefix.enable {
      home.packages = [ pkgs.uutils-coreutils-noprefix ];
    })
    (lib.mkIf config.modules.trashy.enable {
      home.packages = [ pkgs.trashy ];
    })
    (lib.mkIf config.modules.usbutils.enable {
      home.packages = [ pkgs.usbutils ];
    })
  ];
}
