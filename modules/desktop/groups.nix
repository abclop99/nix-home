{ config, lib, ... }:
{
  # Groups only set member options with lib.mkDefault true; disabling a group
  # never disables a member enabled elsewhere.
  options.modules.desktop = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable desktop defaults, including the default group.";
    };
    groups.default.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable default desktop modules: Hyprland, launcher, wallpaper, Firefox, and OpenCode Desktop.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.desktop.enable {
      modules.desktop.groups.default.enable = lib.mkDefault true;
    })
    (lib.mkIf config.modules.desktop.groups.default.enable {
      modules.hyprland.enable = lib.mkDefault true;
      modules.launcher.enable = lib.mkDefault true;
      modules.wallpaper.enable = lib.mkDefault true;
      programs.firefox.enable = lib.mkDefault true;
      modules.ai.opencode-desktop.enable = lib.mkDefault true;
    })
  ];
}
