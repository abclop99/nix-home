# Walker + Elephant launcher, behind Hyprland's SUPER+SPACE bind. The window
# lists desktop entries, calculator answers and commands; commands are completed
# from fish's corpus and run by the same fish.
#
# Elephant is the data provider daemon; Walker is the GTK window and has no
# providers of its own. Both run as user units. Walker's resident service keeps
# the window built across invocations, and `close_when_open` makes the bind a
# toggle.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Pin the helper's interpreters independently of the Elephant unit's
  # environment: python3 is exec'd by absolute path, and fish is on PATH via
  # `runtimeInputs`.
  fishComplete = pkgs.writeShellApplication {
    name = "fish-complete";
    runtimeInputs = [ pkgs.fish ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${../../files/walker/scripts/fish-complete} "$@"
    '';
  };

  # Build-time substitution keeps commands.lua readable rather than generated.
  commandMenu = pkgs.runCommand "elephant-commands-menu" { } ''
    cp ${../../files/elephant/menus/commands.lua} $out
    substituteInPlace $out \
      --replace-fail '@helper@' "${fishComplete}/bin/fish-complete" \
      --replace-fail '@fish@' "${lib.getExe' pkgs.fish "fish"}" \
      --replace-fail '@setsid@' "${lib.getExe' pkgs.util-linux "setsid"}"
  '';
in
{
  options.modules.launcher.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable the Walker launcher and Elephant provider daemon.";
  };

  config = lib.mkIf config.modules.launcher.enable {
    # Elephant has no module option for menus, so deploy the Lua file directly.
    # Its presence makes `elephant listproviders` emit `menus:commands`, which
    # resolves the `menus` entry in `providers.default`.
    xdg.configFile."elephant/menus/commands.lua".source = commandMenu;

    # Elephant gates every menu row on `e.Score > MinScore`, where Score is a
    # fuzzy match of the whole typed line against the entry text (e.g.
    # "feh /home/user/Pic" against "/home/user/Pictures/"). A completion query
    # is a prefix, not a fuzzy match, so every row scores too low and is
    # silently discarded. The default is 10.
    #
    # The per-menu `MinScore` a Lua file can set is unrelated: that one only
    # feeds history scoring. `min_score` in `menus.toml` sets the global
    # threshold; fish has already done the real filtering.
    xdg.configFile."elephant/menus.toml".text = ''
      min_score = -100
    '';

    # Aliases only help when the key is a weak match for everything else:
    # Elephant gives the aliased entry a top score, but Walker re-ranks rows by
    # fuzzy-matching the typed text against the visible text. Avoid keys already
    # in the app name or colliding with common commands.
    xdg.configFile."elephant/config.toml".text = ''
      [providers.desktopapplications.aliases]
      ff = "firefox.desktop"
      kp = "org.keepassxc.KeePassXC.desktop"
      term = "kitty.desktop"
      lw = "librewolf.desktop"
      video = "mpv.desktop"
    '';

    # Hard dependencies of this composite module: the custom unit overrides
    # below assume these services exist. Disable `modules.launcher.enable`
    # instead of these native options.
    services.elephant = {
      enable = true;

      # Build only the providers configured here: unlisted plugins are skipped
      # and their runtime dependencies are left out of Elephant's wrapper PATH.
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
        # The "runner" provider is deliberately absent. When its row is
        # selected, further typing becomes arguments to that command instead of
        # re-querying the providers, so it hides command-menu completions. The
        # command menu covers $PATH discovery on its own (a bare `git` lists
        # `git` and its subcommands).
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

        # `>` normally selects the disabled runner, and a prefix whose provider
        # is absent is skipped rather than erroring, so `>` would become a
        # literal character in the query without this override.
        providers.prefixes = [
          {
            prefix = ">";
            provider = "menus:commands";
          }
        ];
      };

      # Walker merges theme XML over built-in defaults, but a theme's style.css
      # replaces the built-in stylesheet outright. files/walker/style.css
      # carries the built-in rules and only the palette is ours; see its header.
      #
      # The palette comes from config.theme.palette, so this file is generated
      # per specialisation and switched by darkman. Colour-only edits are
      # deliberate: upstream CSS provides the window and item styling.
      theme = {
        name = "catppuccin";
        style = ''
          @define-color window_bg_color ${config.theme.palette.base};
          @define-color accent_bg_color ${config.theme.palette.mauve};
          @define-color theme_fg_color ${config.theme.palette.text};
          @define-color error_bg_color ${config.theme.palette.red};
          @define-color error_fg_color ${config.theme.palette.base};

        ''
        + builtins.readFile ../../files/walker/style.css;
      };
    };

    # Both daemons read config once at startup and neither watches for changes
    # (Elephant only re-parses a menu that declares `RefreshOnChange`), so
    # config edits would leave old settings running. `X-Restart-Triggers` is the
    # sd-switch signal that restarts the unit when listed paths change; listing
    # the config files keeps unrelated home-manager edits from bouncing it.
    systemd.user.services.walker.Unit.X-Restart-Triggers = [
      (toString config.xdg.configFile."walker/config.toml".source)
      (toString config.xdg.configFile."walker/themes/catppuccin/style.css".source)
    ];

    systemd.user.services.elephant.Unit.X-Restart-Triggers = [
      (toString config.xdg.configFile."elephant/menus.toml".source)
      (toString commandMenu)
      (toString config.xdg.configFile."elephant/config.toml".source)
    ];

    # `PartOf` stops the unit with the session; `WantedBy` only starts it.
    systemd.user.services.walker.Unit.PartOf = [ "graphical-session.target" ];

    # The Walker module adds `Requires=elephant.service` through
    # `enableElephantIntegration` (defaulting to `services.elephant.enable`),
    # which would stop Walker whenever sd-switch restarts Elephant for a config
    # change. Override `Requires` with `Wants`: the module's `After=` ordering
    # remains, Walker survives Elephant restarts, and it shows an empty list
    # until Elephant is back.
    systemd.user.services.walker.Unit.Requires = lib.mkForce [ ];
    systemd.user.services.walker.Unit.Wants = [ "elephant.service" ];
  };
}
