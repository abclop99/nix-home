{ config, lib, ... }:
{
  # Groups only set member options with lib.mkDefault true; disabling a group
  # never disables a member enabled elsewhere.
  options.modules.cli = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable CLI defaults, including the default group.";
    };
    groups.default.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable default CLI modules: shell, terminal, and editor.";
    };
    groups.media-tools.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable yt-dlp, exiftool, atomicparsley, and vorbis-tools.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.cli.enable {
      modules.cli.groups.default.enable = lib.mkDefault true;
    })
    (lib.mkIf config.modules.cli.groups.default.enable {
      modules.shell.enable = lib.mkDefault true;
      modules.terminal.enable = lib.mkDefault true;
      modules.editor.enable = lib.mkDefault true;
    })
    (lib.mkIf config.modules.cli.groups.media-tools.enable {
      programs.yt-dlp.enable = lib.mkDefault true;
      modules.exiftool.enable = lib.mkDefault true;
      modules.atomicparsley.enable = lib.mkDefault true;
      modules.vorbis-tools.enable = lib.mkDefault true;
    })
  ];
}
