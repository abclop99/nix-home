# Walker + Elephant: Hyprland's $menu (SUPER+SPACE), replacing bemenu.
#
# Two halves. Elephant is the data provider daemon: it owns the socket at
# $XDG_RUNTIME_DIR/elephant/elephant.sock and answers queries from a set of
# provider plugins (desktop entries, $PATH executables, a calculator, Lua
# menus). Walker is the GTK window; alone it finds nothing, because it has no
# providers of its own.
#
# Both run as user units (services.elephant is unconditional once enabled;
# services.walker.systemd.enable is opt-in). The service mode is what makes
# the launcher feel instant: `walker --gapplication-service` builds the window
# once and blocks on DBus activation, so a later `walker` invocation is
# forwarded to the running instance rather than re-parsing config, themes and
# reconnecting to Elephant. `close_when_open` then makes that forwarded
# invocation a toggle, which is why the bind can be pressed twice safely.
{
  config,
  pkgs,
  ...
}:
{
  services.elephant = {
    enable = true;

    # Restricting the provider set drops the plugins that cannot load, and
    # with them the runtime dependencies they'd otherwise pull in. It is not a
    # size win: nixpkgs builds whichever plugins are listed either way.
    package = pkgs.elephant.override {
      enabledProviders = [
        "desktopapplications"
        "runner"
        "menus"
        "providerlist"
        "calc"
      ];
    };
  };

  services.walker = {
    enable = true;
    systemd.enable = true;

    settings = {
      # Queried together, so one list holds both desktop entries and $PATH
      # executables -- the latter is what bemenu-run gave us and what
      # desktop-entry-only launchers lack.
      #
      # "menus" is inert until a file exists in ~/.config/elephant/menus/:
      # elephant's listproviders, which walker builds its provider map from,
      # emits menus:<name> for each Lua menu and never a bare "menus", so the
      # name resolves to nothing today. It is here for the completion menu
      # planned later; nothing errors while it resolves to nothing.
      providers.default = [
        "desktopapplications"
        "runner"
        "calc"
        "menus"
      ];

      # An empty query is "show me what I can launch", not a calc prompt.
      providers.empty = [
        "desktopapplications"
        "calc"
      ];

      # The runner's default is to keep the whole query as the command name,
      # which makes `grimblast copy area` unlaunchable. Splitting on the first
      # space gives items the argv rest as arguments. Only the delimiter is
      # set: Elephant's own global_argument_delimiter is a separate setting and
      # is already "#", which equals Walker's default.
      providers.argument_delimiter.runner = " ";

      # Explicit rather than relying on the default, because the bind's
      # press-again-closes behaviour depends on it.
      close_when_open = true;
    };

    # A theme is a stylesheet and whichever of Walker's theme files it
    # overrides. The XML files (layout, keybinds, per-provider item layouts)
    # are merged over a fully-populated built-in default, so leaving them out
    # inherits them. The stylesheet is NOT merged: a theme's style.css
    # replaces the built-in one outright (setup_css in src/theme/mod.rs picks
    # the theme's file or the built-in, never both). So files/walker/style.css
    # carries the built-in rules verbatim and only the palette is ours --
    # prepending the colours to an otherwise empty stylesheet leaves a
    # transparent window, since nothing then paints .box-wrapper.
    #
    # The palette is read through config.theme.palette, so this file is
    # generated per specialisation and darkman switches it with everything
    # else. Colour-only edits are deliberate: upstream's rules already give a
    # large centred window its 20px radius and 10px items.
    theme = {
      name = "catppuccin";
      style = ''
        @define-color window_bg_color ${config.theme.palette.base};
        @define-color accent_bg_color ${config.theme.palette.mauve};
        @define-color theme_fg_color ${config.theme.palette.text};
        @define-color error_bg_color ${config.theme.palette.red};
        @define-color error_fg_color ${config.theme.palette.base};

      ''
      + builtins.readFile ../files/walker/style.css;
    };
  };
}
