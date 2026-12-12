{
  pkgs,
  lib,
  config,
  ...
}:
let
  inherit (lib) mkOption types;

  isLight = config.theme.variant == "latte";
  colorScheme = if isLight then "light" else "dark";

  paletteLatte = {
    base = "#eff1f5";
    mantle = "#e6e9ef";
    surface0 = "#ccd0da";
    surface1 = "#bcc0cc";
    surface2 = "#acb0be";
    text = "#4c4f69";
    subtext0 = "#6c6f85";
    overlay0 = "#9ca0b0";
    red = "#d20f39";
    peach = "#fe640b";
    yellow = "#df8e1d";
    green = "#40a02b";
    teal = "#179299";
    sky = "#04a5e5";
    blue = "#1e66f5";
    mauve = "#8839ef";
  };

  paletteFrappe = {
    base = "#303446";
    mantle = "#292c3c";
    surface0 = "#414559";
    surface1 = "#51576d";
    surface2 = "#626880";
    text = "#c6d0f5";
    subtext0 = "#a5adce";
    overlay0 = "#737994";
    red = "#e78284";
    peach = "#ef9f76";
    yellow = "#e5c890";
    green = "#a6d189";
    teal = "#81c8be";
    sky = "#99d1db";
    blue = "#8caaee";
    mauve = "#ca9ee6";
  };

  # nixpkgs passes --name Catppuccin-GTK to upstream install.sh, so the theme
  # directories are Catppuccin-GTK-Light and Catppuccin-GTK-Frappe-Dark.
  # An invalid gtkName results in referencing nonexistent files and broken
  # themes or silent failures on some applications.
  gtkPkg =
    if isLight then
      pkgs.magnetic-catppuccin-gtk.override { shade = "light"; }
    else
      pkgs.magnetic-catppuccin-gtk.override {
        shade = "dark";
        tweaks = [ "frappe" ];
      };
  gtkName = if isLight then "Catppuccin-GTK-Light" else "Catppuccin-GTK-Frappe-Dark";

  # The GTK theme's own index.theme names a recommended icon theme
  # (`IconTheme=Tela-circle`), but that line is metadata nothing in this config
  # ever read -- gtk-theme-name was set and icon theme was not, so every icon
  # lookup fell through to hicolor, which by spec holds only application icons.
  # That is why Elephant's provider icons (utilities-terminal for the runner,
  # accessories-calculator for calc) rendered as the missing-image placeholder:
  # those names live in Adwaita and nowhere on this machine's XDG_DATA_DIRS.
  #
  # Papirus was chosen over the recommended Tela-circle because it carries all
  # of the names Elephant asks for as FULL-COLOUR icons at the sizes a launcher
  # uses. Tela has them too, but accessories-calculator and applications-internet
  # exist there only as -symbolic variants, which GTK4 recolours to the current
  # foreground colour -- so two rows would be tinted glyphs and two full-colour,
  # inside one list. Both variants ship in this one package, and both cover the
  # same names at 16x16/apps.
  iconName = if isLight then "Papirus-Light" else "Papirus-Dark";

  # Theme schedule. Coordinates win when set, and darkman runs its own solar
  # calculation. Otherwise darkman is handed no location at all -- which turns
  # its automatic transitions off, per darkman(1) -- and the fixed times drive
  # it instead. Both are valid states, so an unpopulated private/location.nix
  # is not an error. The `or` defaults keep files predating these keys working.
  location = import ../private/location.nix;
  solar = location.latitude != null && location.longitude != null;

  # HH:MM:SS, enforced. Two parsers with different tolerances read these times:
  # systemd's OnCalendar accepts short forms like "7:00", the lexicographic
  # comparison in scheduleScript does not. A short form still yields a working
  # timer but silently picks the midnight-wrapping branch below, which puts
  # light mode through 00:00-06:59.
  checkTime =
    name: v:
    lib.throwIf (builtins.match "[0-9]{2}:[0-9]{2}:[0-9]{2}" v == null)
      "private/location.nix: ${name} must be HH:MM:SS (got \"${v}\")" v;
  lightAt = checkTime "lightAt" (location.lightAt or "07:00:00");
  darkAt = checkTime "darkAt" (location.darkAt or "19:00:00");

  # HH:MM:SS is zero-padded, so lexicographic comparison is chronological. Which
  # test applies depends only on whether the light window wraps midnight, which
  # is known at eval time -- so the script carries just the branch it needs.
  scheduleScript = pkgs.writeShellScript "darkman-schedule" ''
    now=$(${pkgs.coreutils}/bin/date +%H:%M:%S)
    if ${
      if lightAt < darkAt then
        ''[[ ! "$now" < "${lightAt}" && "$now" < "${darkAt}" ]]''
      else
        ''[[ ! "$now" < "${lightAt}" || "$now" < "${darkAt}" ]]''
    }
    then mode=light
    else mode=dark
    fi
    exec ${pkgs.darkman}/bin/darkman set "$mode"
  '';
in
{
  options.theme = {
    variant = mkOption {
      type = types.enum [
        "latte"
        "frappe"
      ];
      default = "frappe";
      description = "Catppuccin theme variant: latte (light) or frappe (dark).";
    };
    palette = mkOption {
      type = types.attrsOf types.str;
      readOnly = true;
      description = "Color tokens derived from theme.variant.";
    };
  };

  config = {
    theme.palette = if isLight then paletteLatte else paletteFrappe;

    # Per-app opt-in. catppuccin/nix gates every port on
    # `catppuccin.enable && <port>.enable`; `autoEnable` is the separate flag
    # that enrols ports for you. Keeping autoEnable false makes the list below
    # the complete set -- turning it on pulls in every port, including ones
    # that conflict with qt.platformTheme.name="gtk" and the firefox extension
    # config.
    catppuccin = {
      enable = true;
      autoEnable = false;

      flavor = config.theme.variant;
      kitty.enable = true;
      # bat, fish and fzf deliberately absent -- see the ANSI note below.
      helix.enable = true;
      # delta deliberately absent -- see the note below.
      atuin.enable = true;
      zellij.enable = true;
      zathura.enable = true;
      mpv.enable = true;
      # thunderbird absent: the program is no longer enabled (services.nix),
      # and its port applies through a Thunderbird profile rather than a plain
      # config file, so it is the one that would need re-checking per flavour.
      # catppuccin.hyprland stays disabled: window borders and the rest of this
      # config read theme.palette directly (settings.general.col), so its
      # colors block would be unused. It could be turned on now that configType
      # is "lua", if a future theme wanted it.
    };

    gtk = {
      enable = true;
      theme = {
        name = gtkName;
        package = gtkPkg;
      };
      # 26.05 changed gtk4.theme default to null; keep GTK4 mirroring the GTK theme.
      gtk4.theme = config.gtk.theme;
      gtk3.extraConfig.gtk-application-prefer-dark-theme = !isLight;

      # Written as gtk-icon-theme-name in both gtk-3.0 and gtk-4.0 settings.ini,
      # so Walker (GTK4), file dialogs and any other GTK app share one lookup.
      iconTheme = {
        name = iconName;
        package = pkgs.papirus-icon-theme;
      };
    };

    dconf.settings."org/gnome/desktop/interface" = {
      color-scheme = "prefer-${colorScheme}";
    };

    # Route the XDG-portal Settings interface (org.freedesktop.appearance
    # color-scheme) to darkman, so portal-aware apps that "follow system"
    # (Qt/Flutter/Electron — e.g. RustDesk) actually observe dark/light. The
    # dconf setting above only reaches apps that read gsettings/dconf directly
    # (libadwaita); portal-based apps query org.freedesktop.portal.Settings,
    # which had NO backend here — xdg-desktop-portal-hyprland implements no
    # Settings interface, and darkman's own darkman.portal ships UseIn=sway
    # (never auto-selected under Hyprland). Naming darkman explicitly overrides
    # UseIn; its daemon already owns org.freedesktop.impl.portal.desktop.darkman
    # and reports its live mode. NB: this file FULLY REPLACES the system
    # hyprland-portals.conf (first match wins, no merge), so default=hyprland;gtk
    # is restated to keep ScreenCast/Screenshot/GlobalShortcuts routed.
    xdg.configFile."xdg-desktop-portal/hyprland-portals.conf".text = ''
      [preferred]
      default=hyprland;gtk
      org.freedesktop.impl.portal.Settings=darkman
    '';

    # Colour that the TERMINAL owns, not that the programme bakes in.
    #
    # A programme emitting truecolour writes fixed hex into the terminal's
    # cells. That has three consequences, all of them bad here:
    #   1. Scrollback is permanent. Output printed before a darkman switch keeps
    #      the old flavour forever; nothing can recolour it.
    #   2. Long-running processes go stale. fish read its theme once at shell
    #      startup, so a shell open across a transition rendered Frappe
    #      foregrounds on Latte's background -- measured at 1.35:1, about twice
    #      as bad as Latte's own palette problem.
    #   3. Contrast becomes unfixable in one place, since every programme
    #      carries its own copy of the colours.
    # ANSI-indexed output has none of these: the cell stores an index, kitty
    # resolves it at draw time, so scrollback recolours on switch, nothing can
    # be stale, and one edit to programs.kitty.settings reaches everything.
    #
    # So bat uses base16 (basic SGR plus the bright slots -- all sixteen are
    # palette entries) and fish uses its built-in defaults, which are also
    # ANSI. Both are then variant-independent, which is why neither appears in
    # the catppuccin block above. NB base16-256 is NOT equivalent: it reaches
    # into the fixed 6x6x6 cube, which no flavour change touches.
    #
    # The cost is fewer distinct hues than a bespoke truecolour theme. Measured
    # on fish, that trade was strongly favourable: every syntax element on the
    # command line went from 2.30-2.96:1 to clearing 4.5:1.
    programs.bat.config.theme = "base16";

    # Whichever two ANSI grey slots hug the background move one step along the
    # ramp, away from it.
    #
    # ANSI slot names are absolute -- 0 is black through 15 is bright white --
    # and both flavours order them that way by lightness. What differs is which
    # end the background sits at, so which pair goes quiet flips with the
    # variant:
    #
    #             background L   near-background pair        contrast
    #   Latte        0.958       color7, color15             1.91, 1.61
    #   Frappe       0.329       color8, color0              2.23, 1.72
    #
    # That is correct by the convention, not a palette bug. The problem is that
    # base16 themes use those slots as FOREGROUNDS -- bat draws punctuation with
    # color7 on Latte (153 cells in one frame) and line numbers with color8 on
    # Frappe -- so on each variant the two slots nearest the background end up
    # carrying text. Shifting each one step lifts them without turning structure
    # into body text: the slot that carries the most text lands on overlay0 in
    # both flavours, at dL 0.250 on Latte and 0.252 on Frappe. The same
    # perceptual quietness from mirrored slots, which is why this is expressed
    # as a rule rather than two hand-tuned pairs.
    #
    # Tokens rather than hand-picked hex on purpose. The ramp is a designed
    # curve in hue AND chroma -- 264.5 deg at base to 279.3 at text, with chroma
    # rising 4x -- so a value generated by darkening keeps its source's chroma
    # and lands ~15% under-saturated for its new lightness. The tokens sit on
    # the curve by definition.
    #
    # These are deliberately NOT pushed to WCAG AA. They are structure --
    # brackets, separators, box drawing -- which should stay subordinate to text
    # you actually read. Kept ~3:1 clear of the foreground for that reason.
    #
    # The accents are deliberately untouched. A uniform contrast target is
    # self-defeating: a contrast ratio IS a luminance measure, so forcing every
    # accent to 4.5:1 forces them all to the same lightness. Measured, mean
    # accent-to-accent contrast collapses from 1.49 to 1.02 and the palette reads
    # as one dark mass -- chroma barely moves, so it is the lightness spread that
    # is lost, not saturation.
    #
    # Works because kitty takes the last directive and home-manager's settings
    # are emitted after the Catppuccin include.
    programs.kitty.settings =
      if isLight then
        {
          color7 = config.theme.palette.overlay0; # 1.91 -> 2.30
          color15 = config.theme.palette.surface2; # 1.61 -> 1.91
        }
      else
        {
          color8 = config.theme.palette.overlay0; # 2.23 -> 2.87
          color0 = config.theme.palette.surface2; # 1.72 -> 2.23
        };

    # delta uses its OWN defaults, told only which way the background goes.
    #
    # catppuccin.delta pulled in a gitconfig defining every decoration as hex,
    # which measured worse than delta's defaults once delta knew the background
    # was light. Measured on one commit, worst-pair contrast:
    #
    #                              Latte              Frappe
    #   catppuccin feature         2.42  5 sub-AA     2.91  1 sub-AA
    #   bare defaults              1.06  7            3.28  2
    #   defaults + light/dark      2.61  4            3.28  2   <- this
    #
    # Bare defaults are the trap: with no config delta assumes a dark terminal
    # and paints near-black diff backgrounds on Latte, hence 1.06:1. One flag
    # fixes that. On Frappe the flag is a no-op -- delta already assumes dark --
    # so it is set from isLight rather than conditionally omitted, to keep the
    # two variants symmetric and the intent legible.
    #
    # This also drops a whole theme source: no more catppuccin-delta include.
    #
    # The syntax theme is kept separately, because decorations and syntax turn
    # out to be independent choices and the catppuccin feature conflated them.
    # With delta's own decorations, varying only the syntax theme on the same
    # diff:
    #
    #                          Latte  worst/subAA/sub3   Frappe
    #   gruvbox-light           3.30  5  0               (n/a)
    #   Catppuccin              2.96  5  1               4.53  0  0   <- this
    #   delta default / GitHub  2.61  4  1               3.28  2  0
    #   OneHalfLight/Dark       1.08  7  4               2.66  2  1
    #
    # Catppuccin makes delta flawless on Frappe -- the only configuration in the
    # whole audit with nothing below AA -- and beats delta's default on Latte's
    # worst pair. gruvbox-light wins Latte outright, but is a different family
    # in the diff view; Latte's residual 2.96 is its own green, which no
    # truecolour theme choice escapes.
    #
    # Note OneHalf{Light,Dark}, which this config pinned for years to "match
    # Catppuccin's muted feel", is the *worst* option measured -- 1.08:1.
    #
    # No dependency on bat's theme cache: bat 0.26 bundles all four Catppuccin
    # themes, so delta resolves them whether or not `bat cache --build` has run.
    #
    # NB delta's decorations stay truecolour either way, so its output remains
    # baked into scrollback. base16 would make it palette-following but measures
    # worse (1.91 on Latte), and for a structural reason rather than a tunable
    # one: base16 draws code with color7/color15, which are deliberately quiet
    # here because bat uses them for punctuation. One slot cannot be both quiet
    # structure and readable code.
    programs.delta.options = {
      light = isLight;
      syntax-theme = if isLight then "Catppuccin Latte" else "Catppuccin Frappe";
    };

    # `dark` mirrors the base config (frappe). Declared so commands like
    # `home-manager switch --specialisation (darkman get)` work symmetrically.
    specialisation.dark.configuration = {
      theme.variant = "frappe";
    };
    specialisation.light.configuration = {
      theme.variant = "latte";
    };

    services.darkman = {
      enable = true;
      # lat/lng are omitted rather than zeroed when unset: darkman disables
      # automatic transitions when it knows no location, which is what hands
      # the schedule to darkman-schedule.timer below. Zeroed coordinates would
      # instead be believed, putting sunrise and sunset on the equator.
      settings = {
        usegeoclue = false;
      } // lib.optionalAttrs solar {
        lat = location.latitude;
        lng = location.longitude;
      };
      # gsettings broadcast is omitted: org.gnome.desktop.interface schema
      # isn't registered on this system (no gnome-settings-daemon). HM's
      # activation phase writes the color-scheme directly to dconf, which
      # libadwaita apps observe on next launch.
      # The wpaperctl line below is load-bearing, unlike the eww reload beside
      # it: a specialisation swap repoints eww.scss and the watcher fires
      # anyway, but nothing in the wallpaper config depends on theme.variant,
      # so wallpaper.toml is the same store path in both specialisations and
      # sd-switch correctly leaves wpaperd alone. Without the call, a theme
      # transition would not change the wallpaper at all.
      #
      # `|| true` is mandatory rather than defensive. wpaperctl panics outright
      # when the daemon socket is absent -- normal during a restart in flight
      # or a session teardown overlapping a transition -- and under this
      # script's `set -e` plus the ERR trap, a wallpaper that merely failed to
      # shuffle would raise a critical "theme switch failed" popup.
      darkModeScripts.switch-theme = ''
        set -euo pipefail
        trap '${pkgs.libnotify}/bin/notify-send -u critical "theme switch failed" "dark mode"' ERR
        export PATH=${pkgs.nix}/bin:$PATH
        ${config.home.profileDirectory}/bin/home-manager switch \
          --flake /home/abclop99/.config/home-manager#abclop99 \
          --specialisation dark
        ${config.services.wpaperd.package}/bin/wpaperctl next-wallpaper || true
        ${pkgs.eww}/bin/eww reload || true
      '';
      lightModeScripts.switch-theme = ''
        set -euo pipefail
        trap '${pkgs.libnotify}/bin/notify-send -u critical "theme switch failed" "light mode"' ERR
        export PATH=${pkgs.nix}/bin:$PATH
        ${config.home.profileDirectory}/bin/home-manager switch \
          --flake /home/abclop99/.config/home-manager#abclop99 \
          --specialisation light
        ${config.services.wpaperd.package}/bin/wpaperctl next-wallpaper || true
        ${pkgs.eww}/bin/eww reload || true
      '';
    };

    # Fixed-time schedule, used only when no coordinates are set. darkman runs
    # its mode scripts on any transition, manual ones included, so `darkman set`
    # drives the same specialisation switch that a solar transition would --
    # nothing downstream distinguishes the two.
    #
    # One service that reads the clock, rather than one per boundary: Persistent
    # replays a trigger missed while suspended, and systemd tracks one last-fire
    # per timer unit, so a single unit carrying both times replays once instead
    # of two units racing to set opposite modes. Shape follows the hyprshade
    # service/timer pair in modules/hyprland.nix.
    systemd.user.services.darkman-schedule = lib.mkIf (!solar) {
      Unit = {
        Description = "Set darkman mode from a fixed schedule";
        # After, not Wants. darkman.service is BindsTo=graphical-session.target,
        # a requirement dependency, so wanting it lets this unit pull the
        # graphical session up. Were that to happen before Hyprland exists, eww's
        # units -- gated on HYPRLAND_INSTANCE_SIGNATURE -- would be skipped, and
        # when Hyprland then started hyprland-session.target its own BindsTo
        # would already be satisfied, so no start job would be issued and the
        # bars would stay absent for the rest of the session.
        After = [
          "darkman.service"
          "graphical-session.target"
        ];
        PartOf = [ "graphical-session.target" ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${scheduleScript}";
      };
      # Seeds the mode at session start; the timer cannot. It fires only at the
      # boundaries, and Persistent replays an elapse only when one was *missed*
      # while the timer was inactive -- on a first activation there is no stamp
      # file, so systemd records one and waits. Without this a fresh clone keeps
      # whatever mode darkman last held until the next boundary, up to a day off.
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.timers.darkman-schedule = lib.mkIf (!solar) {
      Unit = {
        Description = "Switch theme on a fixed schedule";
      };
      Timer = {
        OnCalendar = [
          lightAt
          darkAt
        ];
        Persistent = true;
      };
      # graphical-session.target, not timers.target: a timer that can elapse
      # outside a graphical session is what would make the dependency above
      # dangerous. Scoped this way Persistent's catch-up also lands at login
      # rather than at boot.
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
