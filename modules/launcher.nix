# Walker + Elephant, behind Hyprland's $menu (SUPER+SPACE). The window lists
# desktop entries, calculator answers and commands; commands are completed from
# fish's corpus and run by the same fish, so a line can be typed, completed and
# executed without leaving the launcher.
#
# Two halves. Elephant is the data provider daemon: it owns the socket at
# $XDG_RUNTIME_DIR/elephant/elephant.sock and answers queries from a set of
# provider plugins (desktop entries, a calculator, Lua menus). Walker is the GTK
# window; alone it finds nothing, because it has no providers of its own.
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
  lib,
  pkgs,
  ...
}:
let
  # The completion helper is a real executable in the store, and this wrapper is
  # what pins it: python3 is exec'd by absolute path, and fish is placed on the
  # PATH that `runtimeInputs` builds. Neither is therefore taken from the
  # Elephant unit's environment.
  fishComplete = pkgs.writeShellApplication {
    name = "fish-complete";
    runtimeInputs = [ pkgs.fish ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${./../files/walker/scripts/fish-complete} "$@"
    '';
  };

  # Substitutes the paths the menu calls -- the helper, fish and setsid -- at
  # build time. `substituteInPlace` is deliberate: the file is otherwise
  # readable as-is, so a reader can see the whole program instead of a generated
  # blob.
  commandMenu = pkgs.runCommand "elephant-commands-menu" { } ''
    cp ${./../files/elephant/menus/commands.lua} $out
    substituteInPlace $out \
      --replace-fail '@helper@' "${fishComplete}/bin/fish-complete" \
      --replace-fail '@fish@' "${lib.getExe' pkgs.fish "fish"}" \
      --replace-fail '@setsid@' "${lib.getExe' pkgs.util-linux "setsid"}"
  '';
in
{
  options.modules.launcher.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable launcher configuration.";
  };

  config = lib.mkIf config.modules.launcher.enable {
    # The command menu is a Lua file Elephant reads from its config dir, so it is
    # deployed with xdg.configFile rather than through any module option
    # (services.elephant has none for menus). Its presence is what makes
    # `elephant listproviders` emit `menus:commands`, which is in turn what makes
    # the "menus" entry in providers.default resolve to something.
    xdg.configFile."elephant/menus/commands.lua".source = commandMenu;

    # Elephant gates EVERY menu row on `e.Score > MinScore`, where Score is a
    # fuzzy match of the whole typed line against the entry's text and MinScore
    # defaults to 10. For a completion menu that is the wrong gate: the query
    # ("feh /home/abclop99/Pic") is not a fuzzy search for the completion
    # ("/home/abclop99/Pictures/"), it is the prefix that produced it. Left at the
    # default, every row scores too low and is silently discarded -- GetEntries
    # runs, shells out to fish, returns rows, and the user sees nothing.
    #
    # The per-menu `MinScore` a Lua file can set is NOT this value: that one only
    # feeds history scoring. This is the global menus config, read from
    # `menus.toml` (LoadConfig("menus") into MenuConfig, whose embedded Config
    # carries the field). Setting it low makes the menu's own filtering -- which
    # is fish's, already done -- the only filter.
    xdg.configFile."elephant/menus.toml".text = ''
      min_score = -100
    '';

    # Elephant reads this once at startup (nothing watches it), so the
    # X-Restart-Triggers on elephant.service below is what makes an edit here take
    # effect on the next switch.
    #
    # Aliases are desktopapplications-only by design: Elephant matches the typed
    # query against the key and gives the identified entry a top score. That score
    # is NOT decisive, because Walker re-ranks every row by fuzzy-matching the
    # typed text against the visible text (sort_items_fuzzy, src/data.rs). So an
    # alias only helps where the alias text is a weak match for anything else --
    # `ff` wins because nothing else starts with it, while `mc` would lose to
    # `mcat` and `mcd` no matter what it pointed at. An alias whose key already
    # appears in the app's name, or which collides with a common command, buys
    # nothing.
    xdg.configFile."elephant/config.toml".text = ''
      [providers.desktopapplications.aliases]
      ff = "firefox.desktop"
      kp = "org.keepassxc.KeePassXC.desktop"
      term = "kitty.desktop"
      lw = "librewolf.desktop"
      video = "mpv.desktop"
    '';

    services.elephant = {
      enable = true;

      # Restricting the provider set drops the plugins that cannot load, and
      # with them the runtime dependencies they'd otherwise pull in. It is not a
      # size win: nixpkgs builds whichever plugins are listed either way.
      package = pkgs.elephant.override {
        enabledProviders = [
          "desktopapplications"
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
        # The "runner" provider is deliberately absent. It and the command menu
        # were competing for the same job and the runner always won: Walker keeps
        # ONE selected row, and when that row is the runner's, further typing goes
        # to its activation as arguments rather than re-querying the providers.
        # So `gi` selected the runner's `git`, everything after it was swallowed
        # as argv, and the command menu was never asked. That is why completions
        # appeared to "not work" for some commands -- it was whichever row
        # happened to be selected, not the command. The command menu covers $PATH
        # discovery on its own (a bare `git` lists `git` and its subcommands), so
        # nothing is lost by dropping the runner.
        #
        # "menus" resolves only if Elephant's listproviders emits a menu, which
        # it does per file in ~/.config/elephant/menus/ -- see the
        # xdg.configFile above, which is what populates that directory.
        providers.default = [
          "desktopapplications"
          "calc"
          "menus"
        ];
        # An empty query is "show me what I can launch", not a calc prompt.
        providers.empty = [
          "desktopapplications"
          "calc"
        ];

        # Explicit rather than relying on the default, because the bind's
        # press-again-closes behaviour depends on it.
        close_when_open = true;

        # Walker's built-in prefixes are otherwise left alone, but `>` points at
        # the runner, which is no longer enabled. A prefix naming a provider that
        # is absent is skipped rather than erroring (query() checks
        # providers.contains_key), so `>` would just become a literal character
        # in the query. Repoint it at the command menu, which is now what
        # enumerates $PATH.
        providers.prefixes = [
          {
            prefix = ">";
            provider = "menus:commands";
          }
        ];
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

    # Both daemons read their configuration once, at startup, and neither watches
    # for changes: Walker has no watcher for config.toml at all, and Elephant only
    # re-parses a menu when the menu declares `RefreshOnChange` (ours does not).
    # So a `home-manager switch` that only edits config would leave both running
    # on the old settings, indefinitely, with nothing to show for it.
    #
    # X-Restart-Triggers is the sd-switch signal for exactly that: it lists paths
    # whose content change should restart the unit. Pointing at the config files
    # (rather than at the whole home-manager-files aggregate) keeps an unrelated
    # edit -- a git config tweak, say -- from bouncing the launcher.
    systemd.user.services.walker.Unit.X-Restart-Triggers = [
      (toString config.xdg.configFile."walker/config.toml".source)
      (toString config.xdg.configFile."walker/themes/catppuccin/style.css".source)
    ];

    systemd.user.services.elephant.Unit.X-Restart-Triggers = [
      (toString config.xdg.configFile."elephant/menus.toml".source)
      (toString commandMenu)
      (toString config.xdg.configFile."elephant/config.toml".source)
    ];

    # PartOf the session target so the unit stops with the session; WantedBy only
    # starts it.
    systemd.user.services.walker.Unit.PartOf = [ "graphical-session.target" ];

    # The HM module gives Walker Requires=elephant.service (through
    # enableElephantIntegration, which defaults to services.elephant.enable).
    # Requires propagates an explicit stop *or restart* of Elephant to Walker, and
    # sd-switch restarts Elephant for its config -- which left the launcher stopped
    # after a switch. Wants keeps the start side and the After= ordering without
    # the stop side: Walker survives an Elephant restart, and shows an empty list
    # until Elephant is back.
    systemd.user.services.walker.Unit.Requires = lib.mkForce [ ];
    systemd.user.services.walker.Unit.Wants = [ "elephant.service" ];
  };
}
