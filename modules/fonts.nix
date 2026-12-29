{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Fonts stay enabled without the desktop group: terminal and headless
  # X11/Wayland apps need them.
  options.modules.fonts.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable shared font configuration.";
  };

  config = lib.mkIf config.modules.fonts.enable {
    home.packages = with pkgs; [
      nerd-fonts.fira-code
      nerd-fonts.victor-mono
      nerd-fonts.symbols-only
      cm_unicode
      # For apps outside Home Manager; nothing here references these two.
      atkinson-hyperlegible
      libertinus
    ];

    fonts.fontconfig.enable = true;
    xdg.configFile."fontconfig/fonts.conf".source = ../files/fontconfig/fonts.conf;
  };
}
