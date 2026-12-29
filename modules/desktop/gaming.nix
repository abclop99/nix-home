{ config, lib, pkgs, ... }:
{
  options.modules = {
    modrinth-app.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the Modrinth App Minecraft launcher.";
    };
    antimicrox = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable the AntiMicroX gamepad mapping tool.";
      };
      autostart = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Start AntiMicroX automatically on login.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.modules.modrinth-app.enable {
      # Minecraft launcher; bundles jdk8/17/21/25.
      # In Java settings use "Detect" (not "Install recommended"); re-Detect if
      # the bundled JDK store path changes after garbage collection.
      home.packages = [ pkgs.modrinth-app ];
    })
    (lib.mkIf config.modules.antimicrox.enable {
      home.packages = [ pkgs.antimicrox ];
    })
    (lib.mkIf (config.modules.antimicrox.enable && config.modules.antimicrox.autostart) {
      xdg.autostart.enable = lib.mkDefault true;
      xdg.autostart.entries = [
        "${pkgs.antimicrox}/share/applications/io.github.antimicrox.antimicrox.desktop"
      ];
    })
  ];
}
