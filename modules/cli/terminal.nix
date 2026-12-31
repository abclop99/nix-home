{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.modules.terminal.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable terminal emulator configuration.";
  };

  config = lib.mkIf config.modules.terminal.enable {
    programs.kitty = {
      enable = lib.mkDefault true;
      shellIntegration.enableFishIntegration = lib.mkDefault true;
      shellIntegration.enableBashIntegration = lib.mkDefault true;
      settings = {
        tab_bar_style = "powerline";
        tab_powerline_style = "slanted";
        tab_title_max_length = 16;

        # Use the "splits" layout: new windows (ctrl+shift+enter) split the
        # focused pane, direction chosen by aspect ratio (wide -> left/right,
        # tall -> top/bottom). Splits is listed first, so it is the default.
        # ctrl+shift+l cycles all three. "stack" is the fullscreen "zoom"
        # layout, also toggled directly with ctrl+shift+z (below); it must be
        # in this list for that toggle to work (toggle_layout delegates to
        # goto_layout, which only accepts enabled layouts).
        enabled_layouts = "splits:split_axis=auto,grid,stack";

        # Opaque: at 0.9 the wallpaper bleed pushed more text/background pairs
        # below 3:1 on Latte (Frappe was slightly better, not enough to split
        # the variants). Hyprland's non-fullscreen window rule (opacity 0.95 in
        # modules/desktop/hyprland.nix) still gives translucency.
        background_opacity = "1.0";

        # Off, so every launch is a plain window. The option also persists the
        # maximized state outside the config, so a maximized session makes
        # later launches and the hyprscratch `term` pad open maximized (Hyprland
        # fullscreen state 1: hides other windows and inhibits idle).
        remember_window_size = "no";

        disable_ligatures = "cursor";

        # Kitty's default (0.4) blends ANSI dim text 60% into the bg,
        # which makes chalk.dim() output (e.g. Claude Code's "Resume
        # this session with…") unreadable on Catppuccin backgrounds.
        dim_opacity = "0.75";
      };

      keybindings = {
        # Toggle the focused window to fullscreen ("zoom") and back.
        "ctrl+shift+z" = "toggle_layout stack";
      };

      font = {
        name = "Fira Code";
        package = pkgs.fira-code;
      };
    };
  };
}
