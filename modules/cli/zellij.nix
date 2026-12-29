{ config, lib, ... }:
{
  config = lib.mkIf config.programs.zellij.enable {
    # Repeated `bind` nodes can't be expressed as a settings attrset, so they go
    # through extraConfig. Catppuccin theming is injected via catppuccin.zellij
    # (programs.zellij.settings) in modules/theme.nix.
    programs.zellij.extraConfig = builtins.readFile ../../files/zellij/keybinds.kdl;
  };
}
