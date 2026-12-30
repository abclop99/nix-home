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
      description = "Enable default desktop modules, applications, and services: Hyprland, launcher, wallpaper, Firefox, OpenCode Desktop, KeePassXC, Zathura, mpv, feh, pavucontrol, mesa-demos, wl-clipboard, Syncthing tray, gnome-keyring, and udiskie.";
    };
    groups.gaming.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable gaming applications: PrismLauncher, Modrinth App, and AntiMicroX.";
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
      programs.keepassxc.enable = lib.mkDefault true;
      programs.zathura.enable = lib.mkDefault true;
      programs.mpv.enable = lib.mkDefault true;
      programs.feh.enable = lib.mkDefault true;
      modules.pavucontrol.enable = lib.mkDefault true;
      modules.mesa-demos.enable = lib.mkDefault true;
      modules.wl-clipboard.enable = lib.mkDefault true;
      modules.syncthingtray.enable = lib.mkDefault true;
      services.gnome-keyring.enable = lib.mkDefault true;
      services.udiskie.enable = lib.mkDefault true;
    })
    (lib.mkIf config.modules.desktop.groups.gaming.enable {
      programs.prismlauncher.enable = lib.mkDefault true;
      modules.modrinth-app.enable = lib.mkDefault true;
      modules.antimicrox.enable = lib.mkDefault true;
      modules.antimicrox.autostart = lib.mkDefault true;
    })
  ];
}
