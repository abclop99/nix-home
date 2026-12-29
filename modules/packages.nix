{
  config,
  lib,
  pkgs,
  ...
}:

let
  cliTools = with pkgs; [
    mosh
    feh
    wl-clipboard
  ];

  apps = with pkgs; [
    pavucontrol
    keepassxc
    mesa-demos
    prismlauncher
    # Minecraft launcher; bundles jdk8/17/21/25.
    # In Java settings use "Detect" (not "Install recommended"); re-Detect if
    # the bundled JDK store path changes after garbage collection.
    modrinth-app
    calibre
    mpc
    qmk
    qmk-udev-rules
    micromamba
  ];

  gaming = with pkgs; [
    antimicrox
  ];
in
{
  options.modules.packages.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable shared package configuration.";
  };

  config = lib.mkIf config.modules.packages.enable {
    home.packages = cliTools ++ apps ++ gaming;

    programs.zathura.enable = true;
    programs.mpv.enable = true;
  };
}
