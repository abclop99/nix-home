{ config, lib, ... }:
{
  config = lib.mkIf config.programs.zellij.enable {
    # Built-in themes selected from the host terminal's light/dark report
    # (mode 2031 / DSR 997). Setting both keeps automatic switching enabled;
    # a static `theme` with at most one of the pair pins one theme instead.
    programs.zellij.settings = {
      theme_dark = lib.mkDefault "catppuccin-frappe";
      theme_light = lib.mkDefault "catppuccin-latte";
    };

    # Repeated `bind` nodes can't be expressed as a settings attrset, so they go
    # through extraConfig.
    programs.zellij.extraConfig = builtins.readFile ../../files/zellij/keybinds.kdl;
  };
}
