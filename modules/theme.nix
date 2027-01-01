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

  # gtkName must match the directories nixpkgs installs: upstream install.sh
  # gets --name Catppuccin-GTK, giving Catppuccin-GTK-Light and
  # Catppuccin-GTK-Frappe-Dark; a mismatch points at nonexistent theme files.
  gtkPkg =
    if isLight then
      pkgs.magnetic-catppuccin-gtk.override { shade = "light"; }
    else
      pkgs.magnetic-catppuccin-gtk.override {
        shade = "dark";
        tweaks = [ "frappe" ];
      };
  gtkName = if isLight then "Catppuccin-GTK-Light" else "Catppuccin-GTK-Frappe-Dark";

  # Set the icon theme explicitly: otherwise GTK falls back to hicolor, which
  # holds only application icons by spec, so Adwaita-named provider icons
  # render as missing-image placeholders.
  #
  # Use Papirus rather than the GTK theme's recommended Tela-circle: Tela
  # ships accessories-calculator and applications-internet only as -symbolic
  # variants, which GTK4 recolours to the foreground colour, mixing tinted
  # glyphs with full-colour icons. Papirus provides Light and Dark full-colour
  # icons from one package.
  iconName = if isLight then "Papirus-Light" else "Papirus-Dark";

  flakeRef = "${config.modules.flake.path}#${config.modules.flake.output}";

  # Include optional module commands in theme switches only while those modules
  # are enabled.
  #
  # `wpaperctl` is load-bearing, unlike `eww reload`: the specialisation swap
  # repoints `eww.scss` and eww's file watcher fires, but `wallpaper.toml` has
  # the same store path in both specialisations, so sd-switch leaves wpaperd
  # alone. Without the call a theme switch would leave the wallpaper unchanged.
  #
  # `|| true` is required: wpaperctl panics when the daemon socket is absent
  # (normal during restart or teardown), which under `set -e` and the ERR trap
  # would raise a critical "theme switch failed" popup.
  themeSwitchScript =
    specialisation:
    ''
      set -euo pipefail
      trap '${pkgs.libnotify}/bin/notify-send -u critical "theme switch failed" "${specialisation} mode"' ERR
      export PATH=${pkgs.nix}/bin:$PATH
      ${config.home.profileDirectory}/bin/home-manager switch \
        --flake ${flakeRef} \
        --specialisation ${specialisation}
    ''
    + lib.optionalString (config.modules.wallpaper.enable && config.services.wpaperd.enable) ''
      ${config.services.wpaperd.package}/bin/wpaperctl next-wallpaper || true
    ''
    + lib.optionalString config.modules.hyprland.enable ''
      ${pkgs.eww}/bin/eww reload || true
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
      description = ''
        Catppuccin variant for `theme.palette` and GUI theme application:
        latte (light) or frappe (dark). Most terminal tools follow the terminal
        palette or light/dark report instead; kitty's palette and delta follow
        this option.
      '';
    };
    palette = mkOption {
      type = types.attrsOf types.str;
      readOnly = true;
      description = "Colour tokens derived from theme.variant.";
    };
  };

  options.modules.theme.enable = mkOption {
    type = types.bool;
    default = true;
    description = ''
      Enable theme application: Catppuccin ports, GTK and icon themes,
      kitty colour overrides, delta, darkman and its portal Settings route,
      and the `light`/`dark` specialisations. The portal route is configured
      only while darkman is enabled. When disabled, `theme.palette` remains
      available and terminal-facing tools still follow the terminal palette
      or light/dark report, which suits SSH-only hosts.
    '';
  };

  config = lib.mkMerge [
    {
      theme.palette = if isLight then paletteLatte else paletteFrappe;

      # Set this even when theme application is off; leaving it unset makes
      # catppuccin/nix treat the module as legacy-enabled and emit its
      # auto-enroll warning. `mkDefault` still lets consumers opt in.
      catppuccin.autoEnable = lib.mkDefault false;
    }
    (lib.mkIf config.modules.theme.enable {
      # Per-app opt-in. catppuccin/nix gates every port on
      # `catppuccin.enable && <port>.enable`; with `autoEnable` false this
      # list is the complete set, avoiding ports that conflict with
      # qt.platformTheme.name="gtk" and the firefox extension config.
      catppuccin = {
        enable = lib.mkDefault true;
        flavor = config.theme.variant;
        kitty.enable = lib.mkDefault true;
        zathura.enable = lib.mkDefault true;
        mpv.enable = lib.mkDefault true;
        # Terminal-facing ports deliberately absent:
        # - bat, fish, fzf, and Atuin use ANSI or built-in palette colours.
        # - Helix and Zellij select built-in dark/light themes from the host
        #   terminal's light/dark report.
        # - delta is configured below.
        # `catppuccin.hyprland` stays disabled: Hyprland reads `theme.palette`
        # directly for borders and shadows (in modules/desktop/hyprland.nix),
        # so the port's colour settings would be unused.
      };

      gtk = {
        enable = lib.mkDefault true;
        theme = {
          name = gtkName;
          package = gtkPkg;
        };
        # gtk4.theme defaults to null; set it so GTK4 mirrors the GTK theme.
        gtk4.theme = config.gtk.theme;
        gtk3.extraConfig.gtk-application-prefer-dark-theme = !isLight;

        # Written as gtk-icon-theme-name in both gtk-3.0 and gtk-4.0
        # settings.ini, so Walker (GTK4), file dialogs, and other GTK apps share
        # one lookup.
        iconTheme = {
          name = iconName;
          package = pkgs.papirus-icon-theme;
        };
      };

      dconf.settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-${colorScheme}";
      };

      # Route portal Settings to darkman so portal-aware apps follow the theme
      # (Qt/Flutter/Electron, e.g. RustDesk); dconf above reaches only gsettings
      # readers like libadwaita. Hyprland's portal has no Settings interface,
      # and darkman's portal backend declares `UseIn=sway`, so it is not
      # selected under Hyprland; route Settings to darkman explicitly, but only
      # while `services.darkman.enable` is true, or queries would hit a stopped
      # daemon.
      #
      # This user config replaces the system hyprland-portals.conf (one file is
      # read, no merge), so restate default=hyprland;gtk for other portals.
      xdg.configFile."xdg-desktop-portal/hyprland-portals.conf".text = ''
        [preferred]
        default=hyprland;gtk
      ''
      + lib.optionalString config.services.darkman.enable ''
        org.freedesktop.impl.portal.Settings=darkman
      '';

      # These overrides keep the ANSI grey slots bat uses for punctuation and
      # line numbers legible. bat's base16 theme draws punctuation with color7
      # on Latte and line numbers with color8 on Frappe; ANSI numbering follows
      # lightness, so the background-end pair flips with variant. overlay0 for
      # the busier slot and surface2 for the other puts both one step from the
      # background either way.
      #
      # Palette tokens keep the ramp's hue and chroma variation that darkened
      # hex loses. These sit below WCAG AA because they are structure (brackets,
      # separators, box drawing), not body text; forcing accents to AA collapses
      # their lightness spread. Home Manager emits these after the Catppuccin
      # include, and kitty takes the last directive.
      programs.kitty.settings =
        if isLight then
          {
            color7 = config.theme.palette.overlay0;
            color15 = config.theme.palette.surface2;
          }
        else
          {
            color8 = config.theme.palette.overlay0;
            color0 = config.theme.palette.surface2;
          };

      # Keep `catppuccin.delta` disabled: it pins every decoration to hex, which
      # is worse than delta's own defaults once delta knows the background is
      # light. Without `light` delta assumes a dark terminal and paints
      # near-black diff backgrounds on Latte; it is a no-op on Frappe but set
      # from isLight so the variants stay symmetric.
      #
      # The syntax theme is independent of decorations. Catppuccin Latte/Frappe
      # fits both variants (gruvbox-light is slightly better on Latte but
      # changes family in the diff view), and bat bundles both themes so no
      # `bat cache --build` is needed. Decorations stay truecolour and bake into
      # scrollback: base16 would follow the palette, but it draws code with
      # color7/color15, which are deliberately quiet for bat's punctuation; one
      # slot cannot be quiet structure and readable code at once.
      programs.delta.options = {
        light = isLight;
        syntax-theme = if isLight then "Catppuccin Latte" else "Catppuccin Frappe";
      };

      # Pin both variants so commands like
      # `home-manager switch --specialisation (darkman get)` work
      # symmetrically regardless of the base theme.variant.
      specialisation.dark.configuration = {
        theme.variant = "frappe";
      };
      specialisation.light.configuration = {
        theme.variant = "latte";
      };

      services.darkman = {
        enable = lib.mkDefault true;
        # Darkman settings, including geolocation, are consumer-owned via
        # `services.darkman.settings`; leaving `settings` empty generates no
        # config file.

        # The switch scripts cannot call gsettings: darkman runs as a systemd
        # user service and does not inherit the session's
        # `GSETTINGS_SCHEMA_DIR` (set by `modules/desktop/gtk-schemas.nix`
        # when enabled), so the `org.gnome.desktop.interface` schema is
        # unavailable. Activation applies the color-scheme via
        # `dconf.settings` above.
        darkModeScripts.switch-theme = themeSwitchScript "dark";
        lightModeScripts.switch-theme = themeSwitchScript "light";
      };

      # Keep darkman running across activations; a changed unit applies only
      # after logout, reboot, or a manual restart. An activation triggered by
      # darkman runs inside darkman.service, so stopping the unit (because it
      # changed) kills the activation after some units stop and before they
      # restart.
      systemd.user.services.darkman = lib.mkIf config.services.darkman.enable {
        Unit.X-SwitchMethod = "keep-old";
      };
    })
  ];
}
