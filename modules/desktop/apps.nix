{ config, lib, pkgs, ... }:
{
  options.modules = {
    pavucontrol.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the PulseAudio volume control application.";
    };
    mesa-demos.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable Mesa OpenGL diagnostic tools.";
    };
    wl-clipboard.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable Wayland clipboard utilities wl-copy and wl-paste.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.pavucontrol.enable {
      home.packages = [ pkgs.pavucontrol ];
    })
    (lib.mkIf config.modules.mesa-demos.enable {
      home.packages = [ pkgs.mesa-demos ];
    })
    (lib.mkIf config.modules.wl-clipboard.enable {
      home.packages = [ pkgs.wl-clipboard ];
    })
  ];
}
