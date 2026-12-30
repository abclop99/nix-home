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

        # Opaque. At 0.9 the wallpaper bled into every default-background
        # cell, which under Latte cost real readability: a contrast audit
        # found that the bleed pushed more pairs below 3:1 and AA. (Under
        # Frappe it slightly helped, since darkening a dark background raises
        # contrast -- but not enough to justify keeping the variants apart.)
        # Hyprland applies "match:fullscreen 0, opacity 0.95"
        # (modules/desktop/hyprland.nix), so non-fullscreen windows keep the
        # translucent look regardless.
        background_opacity = "1.0";

        # Off, so every launch is a plain window. Since kitty 0.49.0 this option
        # also remembers the maximized/unmaximized state, and that state is
        # saved outside the config -- so a single session that ended maximized
        # made every later launch come back maximized, whatever the config
        # said. Hyprland reports that as fullscreen state 1, which hides the
        # other windows on the workspace and inhibits idle. Leaving it on also
        # maximized the hyprscratch `term` pad (same kitty, plus hyprscratch's
        # `float;`), which is what made the pad spawn gap-less but under the bar.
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
