{ config, lib, pkgs, ... }:
{
  options.modules = {
    exiftool.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable exiftool for reading and editing file metadata.";
    };
    atomicparsley.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable AtomicParsley for MPEG-4 metadata editing.";
    };
    vorbis-tools.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable vorbis-tools for Ogg Vorbis audio utilities.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.exiftool.enable {
      home.packages = [ pkgs.exiftool ];
    })
    (lib.mkIf config.modules.atomicparsley.enable {
      home.packages = [ pkgs.atomicparsley ];
    })
    (lib.mkIf config.modules.vorbis-tools.enable {
      home.packages = [ pkgs.vorbis-tools ];
    })
  ];
}
