{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # theme.palette carries the leading '#' that CSS wants; Hyprland's rgb()
  # takes bare hex. A malformed colour there is a silent config error, not a
  # build failure, so this conversion is done once rather than by hand.
  hex = lib.removePrefix "#";
  inherit (config.theme) palette;
  isLight = config.theme.variant == "latte";

  # hyprscratch tracks its own branch (see the flake input). One binding for
  # the daemon unit and both toggle binds, so they can never disagree about
  # which build talks to the socket.
  hyprscratch = inputs.hyprscratch.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # ---- Lua renderer helpers -------------------------------------------------
  # configType is "lua": every `settings` attribute becomes an hl.<name>(...)
  # call, and a list becomes one call per element. Hyprland's Lua bind syntax
  # is "SUPER + SHIFT + Q"; the old hyprlang form was "SUPER SHIFT, Q". The
  # modifier is kept in one place and the dispatcher is a raw Lua expression
  # (mkLuaInline), because Hyprland dispatchers are objects, not strings.
  mod = "SUPER";
  # `mods` is what follows $mod ("SHIFT", "CTRL SHIFT"); `bare` means the key
  # carries no modifier at all (Print, media keys, mouse buttons).
  luaKey =
    {
      mods ? "",
      bare ? false,
    }:
    key:
    if bare then
      key
    else if mods == "" then
      "${mod} + ${key}"
    else
      "${mod} + ${lib.concatStringsSep " + " (lib.splitString " " mods)} + ${key}";
  inline = lib.generators.mkLuaInline;
  # One hl.bind(...) call. `opts` carries what bindel/bindl/bindm used to say
  # by key name: locked, repeating, mouse.
  mkBind =
    {
      mods ? "",
      bare ? false,
      key,
      dsp,
      opts ? null,
    }:
    {
      _args = [
        (luaKey { inherit mods bare; } key)
        (inline dsp)
      ]
      ++ lib.optional (opts != null) opts;
    };

  # Typed arguments for mkBind, exposed through modules.hyprland.extraBinds.
  bindType = lib.types.submodule {
    options = {
      mods = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Modifiers added after Super, separated by spaces.";
      };
      bare = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Use `key` as-is without adding modifiers; `mods` is ignored.";
      };
      key = lib.mkOption {
        type = lib.types.str;
        description = "Key name, or the full key expression when `bare` is true.";
      };
      dsp = lib.mkOption {
        type = lib.types.str;
        description = "Raw Lua dispatcher expression.";
      };
      opts = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
        default = null;
        description = "Optional arguments passed to the binding.";
      };
    };
  };

  # GSettings schema dirs to hand the session; see the GSETTINGS_SCHEMA_DIR env
  # entry below for why. nixpkgs installs these under share/gsettings-schemas/
  # <name>/, one level deeper than the share/glib-2.0/schemas that GLib scans.
  schemaDirs =
    lib.concatMapStringsSep ":" (p: "${p}/share/gsettings-schemas/${p.name}/glib-2.0/schemas")
      [
        pkgs.gsettings-desktop-schemas
        pkgs.gtk3
      ];

  # eww's scripts with their interpreters and ripgrep resolved to store paths.
  # get-sound-info's `@rg@` placeholder is substituted below so the bar does not
  # rely on ripgrep being on PATH. The sources are not executable and every call
  # site names an interpreter, so this sets the exec bit too; get-brightness is
  # then invoked as ./scripts/get-brightness and needs no python3 on PATH. The
  # bash call sites are unaffected either way, since `bash foo` ignores foo's
  # shebang.
  #
  # This output's hash moves whenever python3, bash, or ripgrep does, so a
  # nixpkgs bump now also fires eww-bars' X-Restart-Triggers. Harmless, but it
  # shows up in the journal.
  ewwScripts =
    pkgs.runCommand "eww-scripts"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.bash
        ];
      }
      ''
        cp -r ${../../files/eww/scripts} $out
        chmod -R u+w $out
        chmod +x $out/*
        patchShebangs $out
        substituteInPlace $out/get-sound-info \
          --replace-fail '@rg@' "${pkgs.ripgrep}/bin/rg"
      '';

  # Brightnessctl has not had a release since 2020. There are
  # some nice new features on `master`.
  # https://github.com/Hummer12007/brightnessctl/issues/90
  newBrightnessctl = pkgs.brightnessctl.overrideAttrs (old: {
    version = "git"; # usually harmless to omit
    src = pkgs.fetchFromGitHub {
      owner = "Hummer12007";
      repo = "brightnessctl";
      rev = "e70bc55cf053caa285695ac77507e009b5508ee3";
      sha256 = "sha256-agteP/YPlTlH8RwJ9P08pwVYY+xbHApv9CpUKL4K0U0=";
    };
    postPatch = ''
      substituteInPlace configure \
        --replace-fail "pkg-config" "$PKG_CONFIG"

      substituteInPlace 90-brightnessctl.rules \
        --replace-fail /bin/ ${pkgs.coreutils}/bin/
    '';
    configurePhase = "./configure --enable-logind";
  });
in
{
  options.modules.hyprland.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable Hyprland configuration.";
  };

  options.modules.hyprland.extraBinds = lib.mkOption {
    type = lib.types.listOf bindType;
    default = [ ];
    description = "Additional Hyprland key bindings.";
  };

  config = lib.mkIf config.modules.hyprland.enable {

    # Other packages
    home.packages = with pkgs; [
      networkmanagerapplet # Systray for NetworkManager
      grimblast # Screenshot tool for hyprland

      # Tools reached for at runtime by bare name. NOT the full inventory of
      # what eww's scripts need: get-sound-info's ripgrep path and script
      # interpreters are pinned in ewwScripts, so they do not resolve from PATH.
      # Nor is everything here a script dependency -- brightnessctl is called
      # from controls.yuck's :onchange.
      jaq
      socat
      pamixer # Volume info and control
      pulseaudio # pactl subscribe
      # brightnessctl # Brightness control
      newBrightnessctl # New brightnessctl from GitHub
      hyprscratch # Yakuake-like terminal pad; config in hypr/hyprscratch.conf
      # On PATH for manual use -- `hyprshade on blue-light-filter`, `off`,
      # `toggle`, `current`, `ls`. The reload hook and
      # systemd.user.services.hyprshade use the absolute store path.
      #
      # Use nixpkgs' build rather than upstream's flake so the CLI and service
      # share one derivation wrapped with this nixpkgs' Hyprland.
      hyprshade
    ];

    # Hyprland itself: the composite module's settings and session units assume
    # the compositor is enabled. Disable `modules.hyprland.enable` instead.
    wayland.windowManager.hyprland = {
      enable = true;
      # Hyprland only uses Lua now
      configType = "lua";
      xwayland.enable = lib.mkDefault true;

      plugins = with pkgs; [
        # i3/sway like layout
        hyprlandPlugins.hy3
      ];

      settings = {
        # Program paths are Lua locals in the generated file (configType is
        # "lua", which has no `$var` indirection). The bar is not here: it runs
        # as the eww-daemon and eww-bars user units below. When the launcher
        # module is enabled, `menu` is walker, resolved through
        # modules/desktop/launcher.nix's service package so the bind and the
        # resident service are the same build.
        terminal = {
          _var = "${pkgs.kitty}/bin/kitty";
        };
        lock = {
          _var = "${pkgs.systemd}/bin/loginctl lock-session";
        };

        # Environment. Each entry is hl.env(name, value).
        env = [
          {
            _args = [
              "HYPRCURSOR_THEME"
              "rose-pine-hyprcursor"
            ];
          }
          {
            _args = [
              "HYPRCURSOR_SIZE"
              "24"
            ];
          }
          # GTK reads text-scaling-factor from the org.gnome.desktop.interface
          # schema (gsettings-desktop-schemas) to derive xft-dpi. Without it GTK
          # leaves xft-dpi at -1; Firefox computes pt * dpi / 72, yielding a
          # negative font size and vanishing chrome labels. gtk3 is included
          # for org.gtk.Settings.FileChooser, whose absence aborts GTK3's
          # in-process file chooser (see modules/desktop/firefox.nix).
          # GSETTINGS_SCHEMA_DIR is additive alongside XDG_DATA_DIRS; wrapped
          # apps already carry their own copies.
          {
            _args = [
              "GSETTINGS_SCHEMA_DIR"
              schemaDirs
            ];
          }
        ];

        # Nested options are one hl.config({ ... }) table. The dotted hyprlang
        # keys become real nesting: col.active_border is a gradient table.
        config = {
          general = {
            gaps_in = 5;
            gaps_out = 20;

            # border_size and the 45deg gradient are the shipped config's
            # shape; the colours are Catppuccin's, so they follow darkman
            # between Latte and Frappe. mauve -> blue is the recognisably
            # Catppuccin pair and keeps each accent's lightness spread in both
            # variants, unlike the stock cyan-to-green chosen against a dark
            # background only. Border contrast is judged against the wallpaper,
            # not the text-against-`base` rules used elsewhere. Inactive is
            # surface1, a step above the window background, so an unfocused
            # border reads as present but subordinate.
            border_size = 2;
            col = {
              active_border = {
                colors = [
                  "rgb(${hex palette.mauve})"
                  "rgb(${hex palette.blue})"
                ];
                angle = 45;
              };
              inactive_border = "rgb(${hex palette.surface1})";
            };

            # Enable hy3 layout
            layout = "hy3";
          };

          decoration = {
            rounding = 5;

            blur = {
              enabled = true;
              size = 3;
              passes = 1;

              vibrancy = 0.1696;
            };

            # Frappe uses the conventional dark drop at Hyprland's compiled
            # defaults, written out so the two variants sit side by side.
            #
            # Latte uses a pale rim in `base`: its window is L 0.958 (OKLCH),
            # so a dark accent would sit between a near-white window and a dark
            # wallpaper, flipping polarity across 2px. `base` outside the border
            # too gives light on both sides, mirroring Frappe's geometry; range
            # and alpha are the smallest that register.
            shadow = {
              enabled = true;
              range = if isLight then 6 else 4;
              render_power = if isLight then 2 else 3;
              color = if isLight then "rgba(${hex palette.base}88)" else "rgba(1a1a1aee)";
            };
          };

          misc = {
            # Disable hypr-chan
            force_default_wallpaper = 0;
            # Variable refresh rate
            vrr = 1;
          };

          binds = {
            # Switching to a numbered workspace also hides whatever
            # special workspace is showing, so the overlay does not
            # outlive the switch.
            hide_special_on_workspace_change = true;
          };

          # Input config
          input = {
            # Enable numlock by default
            numlock_by_default = true;

            # Touchpad scroll direction
            touchpad = {
              natural_scroll = true;
            };

            # Fix menus closing immediately
            # mouse_refocus=false;
          };
        };

        # Binds. The old bindel/bindl/bindm key names are now bind options.
        bind = [
          # Keybinds for launching stuff
          (mkBind {
            key = "RETURN";
            dsp = "hl.dsp.exec_cmd(terminal)";
          })
          # Yakuake-like terminal pad. The pad itself is defined in
          # hypr/hyprscratch.conf and the daemon is the hyprscratch unit.
          (mkBind {
            key = "T";
            dsp = "hl.dsp.exec_cmd(\"${hyprscratch}/bin/hyprscratch toggle term\")";
          })
          (mkBind {
            bare = true;
            key = "Print";
            dsp = "hl.dsp.exec_cmd(\"grimblast copy area\")";
          })

          ## Keybinds for window managment
          # Close window
          (mkBind {
            mods = "SHIFT";
            key = "Q";
            dsp = "hl.dsp.window.close()";
          })
          # Toggle fullscreen (state 2): fills the output and covers the bar;
          # maximise (state 1) stops at the bar's strut. `action` must be
          # explicit because the mode default is "toggle" (not "become
          # fullscreen"); "set" and "unset" set state.
          (mkBind {
            key = "F";
            dsp = ''hl.dsp.window.fullscreen({ action = "toggle", mode = "fullscreen" })'';
          })
          # Toggle floating
          (mkBind {
            mods = "SHIFT";
            key = "SPACE";
            dsp = "hl.dsp.window.float({ action = \"toggle\" })";
          })
          ## Splitting containers
          # Split opposite
          (mkBind {
            key = "V";
            dsp = "hl.plugin.hy3.make_group(\"opposite\", { ephemeral = true })";
          })
          ## Changing container layout
          # Toggle tabs
          (mkBind {
            key = "W";
            dsp = "hl.plugin.hy3.change_group(\"toggletab\")";
          })
          # Switch between vertical/horizontal (if untabbed)
          (mkBind {
            key = "E";
            dsp = "hl.plugin.hy3.change_group(\"opposite\")";
          })

          # Raise/lower focus
          (mkBind {
            key = "a";
            dsp = "hl.plugin.hy3.change_focus(\"raise\")";
          })
          (mkBind {
            mods = "SHIFT";
            key = "a";
            dsp = "hl.plugin.hy3.change_focus(\"lower\")";
          })

          # Move focus using mod + arrow keys
          (mkBind {
            key = "left";
            dsp = "hl.plugin.hy3.move_focus(\"l\")";
          })
          (mkBind {
            key = "up";
            dsp = "hl.plugin.hy3.move_focus(\"u\")";
          })
          (mkBind {
            key = "down";
            dsp = "hl.plugin.hy3.move_focus(\"d\")";
          })
          (mkBind {
            key = "right";
            dsp = "hl.plugin.hy3.move_focus(\"r\")";
          })
          # hjkl -> ynio on norman layout
          # jkl; -> nioh on Norman layout
          (mkBind {
            key = "n";
            dsp = "hl.plugin.hy3.move_focus(\"l\")";
          })
          (mkBind {
            key = "i";
            dsp = "hl.plugin.hy3.move_focus(\"d\")";
          })
          (mkBind {
            key = "o";
            dsp = "hl.plugin.hy3.move_focus(\"u\")";
          })
          (mkBind {
            key = "h";
            dsp = "hl.plugin.hy3.move_focus(\"r\")";
          })

          # Move windows using mod + arrow keys
          # Will move windows in/out of groups
          (mkBind {
            mods = "SHIFT";
            key = "left";
            dsp = "hl.dsp.window.move({ direction = \"l\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "up";
            dsp = "hl.dsp.window.move({ direction = \"u\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "down";
            dsp = "hl.dsp.window.move({ direction = \"d\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "right";
            dsp = "hl.dsp.window.move({ direction = \"r\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "n";
            dsp = "hl.dsp.window.move({ direction = \"l\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "i";
            dsp = "hl.dsp.window.move({ direction = \"d\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "o";
            dsp = "hl.dsp.window.move({ direction = \"u\", group_aware = true })";
          })
          (mkBind {
            mods = "SHIFT";
            key = "h";
            dsp = "hl.dsp.window.move({ direction = \"r\", group_aware = true })";
          })

          # Move windows or full groups using mod + arrow keys
          (mkBind {
            mods = "CTRL SHIFT";
            key = "left";
            dsp = "hl.plugin.hy3.move_window(\"l\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "up";
            dsp = "hl.plugin.hy3.move_window(\"u\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "down";
            dsp = "hl.plugin.hy3.move_window(\"d\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "right";
            dsp = "hl.plugin.hy3.move_window(\"r\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "n";
            dsp = "hl.plugin.hy3.move_window(\"l\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "i";
            dsp = "hl.plugin.hy3.move_window(\"d\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "o";
            dsp = "hl.plugin.hy3.move_window(\"u\")";
          })
          (mkBind {
            mods = "CTRL SHIFT";
            key = "h";
            dsp = "hl.plugin.hy3.move_window(\"r\")";
          })

          # Move workspaces between monitors
          (mkBind {
            mods = "CTRL";
            key = "left";
            dsp = "hl.dsp.workspace.move({ monitor = \"l\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "up";
            dsp = "hl.dsp.workspace.move({ monitor = \"u\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "down";
            dsp = "hl.dsp.workspace.move({ monitor = \"d\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "right";
            dsp = "hl.dsp.workspace.move({ monitor = \"r\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "n";
            dsp = "hl.dsp.workspace.move({ monitor = \"l\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "i";
            dsp = "hl.dsp.workspace.move({ monitor = \"d\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "o";
            dsp = "hl.dsp.workspace.move({ monitor = \"u\" })";
          })
          (mkBind {
            mods = "CTRL";
            key = "h";
            dsp = "hl.dsp.workspace.move({ monitor = \"r\" })";
          })

          # Special workspace (scratchpad) managed by hyprscratch; `toggle
          # magic` targets special:magic. The move bind below needs the full
          # name because window.move takes a workspace selector; capture rules
          # live in hypr/hyprscratch.conf.
          (mkBind {
            key = "S";
            dsp = "hl.dsp.exec_cmd(\"${hyprscratch}/bin/hyprscratch toggle magic\")";
          })
          # Move the focused window in or out of the pad. A static
          # window.move can only send it in; moving out needs the active
          # normal workspace. The pad is hidden only when the move empties
          # it, so a pad with other windows stays visible.
          (mkBind {
            mods = "SHIFT";
            key = "S";
            dsp = ''
              function()
                local win = hl.get_active_window()
                if not win or not win.workspace then
                  return
                end

                if win.workspace.name == "special:magic" then
                  local target = hl.get_active_workspace()
                  if not target or not target.addressable_name then
                    return
                  end

                  hl.dispatch(hl.dsp.window.move({
                    workspace = target.addressable_name,
                    follow = false,
                  }))

                  local magic = hl.get_workspace("special:magic")
                  if magic and magic.active and magic.windows == 0 then
                    hl.dispatch(hl.dsp.workspace.toggle_special("magic"))
                  end
                else
                  hl.dispatch(hl.dsp.window.move({
                    workspace = "special:magic",
                    follow = false,
                  }))
                end
              end
            '';
          })

          # Media keys: bindel was repeat+locked, bindl was locked.
          (mkBind {
            bare = true;
            key = "XF86AudioRaiseVolume";
            dsp = "hl.dsp.exec_cmd(\"wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+\")";
            opts = {
              locked = true;
              repeating = true;
            };
          })
          (mkBind {
            bare = true;
            key = "XF86AudioLowerVolume";
            dsp = "hl.dsp.exec_cmd(\"wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-\")";
            opts = {
              locked = true;
              repeating = true;
            };
          })
          (mkBind {
            bare = true;
            key = "XF86AudioMute";
            dsp = "hl.dsp.exec_cmd(\"wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle\")";
            opts.locked = true;
          })
          (mkBind {
            bare = true;
            key = "XF86AudioMicMute";
            dsp = "hl.dsp.exec_cmd(\"wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle\")";
            opts.locked = true;
          })

          # Move/resize mouse with mod + LMB/RMB and dragging
          (mkBind {
            key = "mouse:272";
            dsp = "hl.dsp.window.drag()";
            opts.mouse = true;
          })
          (mkBind {
            key = "mouse:273";
            dsp = "hl.dsp.window.resize()";
            opts.mouse = true;
          })
          (mkBind {
            mods = "SHIFT";
            key = "mouse:272";
            dsp = "hl.dsp.window.resize()";
            opts.mouse = true;
          })
        ]
        ++ lib.optionals config.modules.launcher.enable [
          (mkBind {
            key = "SPACE";
            dsp = "hl.dsp.exec_cmd(menu)";
          })
        ]
        ++ lib.optionals (config.modules.wallpaper.enable && config.services.wpaperd.enable) [
          # Shuffle the wallpaper now. With no monitor argument this
          # advances every output, and each keeps its own queue, so the
          # two land on different images. wpaperctl comes from
          # services.wpaperd.package so the CLI can never be a different
          # version from the daemon.
          (mkBind {
            key = "B";
            dsp = "hl.dsp.exec_cmd(\"${config.services.wpaperd.package}/bin/wpaperctl next-wallpaper\")";
          })
        ]
        ++ lib.optionals config.services.hypridle.enable [
          # Manual lock runs through loginctl and hypridle's lock_cmd.
          (mkBind {
            key = "L";
            dsp = "hl.dsp.exec_cmd(lock)";
          })
        ]
        ++ (
          # workspaces Shortcuts
          # binds $mod + [shift +] {1..10} to [move to] workspace {1..10}
          builtins.concatLists (
            builtins.genList (
              x:
              let
                ws =
                  let
                    c = (x + 1) / 10;
                  in
                  builtins.toString (x + 1 - (c * 10));
              in
              [
                (mkBind {
                  key = ws;
                  dsp = "hl.dsp.focus({ workspace = ${toString (x + 1)} })";
                })
                (mkBind {
                  mods = "SHIFT";
                  key = ws;
                  dsp = "hl.dsp.window.move({ workspace = ${toString (x + 1)} })";
                })
              ]
            ) 10
          )
        )
        ++ map mkBind config.modules.hyprland.extraBinds;

        # Window rules
        window_rule = [
          # Add slight transparency to non-fullscreen windows
          {
            match.fullscreen = false;
            opacity = 0.95;
          }

          # Inhibit idle when fullscreen
          {
            match.fullscreen = true;
            idle_inhibit = "fullscreen";
          }

          # Floating, pinned, small in corner Picure-in-Picture window
          {
            match = {
              class = "firefox";
              title = "Picture-in-Picture";
            };
            float = true;
          }
          {
            match = {
              class = "firefox";
              title = "Picture-in-Picture";
            };
            pin = true;
          }
          {
            match = {
              class = "firefox";
              title = "Picture-in-Picture";
            };
            size = "240 135";
          }
          {
            match = {
              class = "firefox";
              title = "Picture-in-Picture";
            };
            move = "990 550";
          }
          # Make slightly transparent when not fullscreen
          {
            match = {
              class = "firefox";
              title = "Picture-in-Picture";
              fullscreen = false;
            };
            opacity = 0.9;
          }

          # Fix menus closing in a few applications
          {
            match.class = "^(steam)$";
            stay_focused = true;
          }
          {
            match.class = "^(zoom)$";
            stay_focused = true;
          }
        ];
      }
      // lib.optionalAttrs config.modules.launcher.enable {
        menu = {
          _var = "${config.services.walker.package}/bin/walker";
        };
      };

      # Runs on every config reload.
      extraConfig = ''
        hl.exec_cmd("${pkgs.hyprshade}/bin/hyprshade auto")
      '';

      # Extra Lua files under ~/.config/hypr; keys become module names, with a
      # require(...) added to hyprland.lua. Use this instead of xdg.configFile
      # plus a manual require in extraConfig when helper code grows.
      extraLuaFiles = { };
    };

    # Cursors: Breeze XCursor for XWayland/XCursor clients and the
    # rose-pine-hyprcursor theme via HYPRCURSOR_THEME plus the data symlink
    # below.
    home.pointerCursor = {
      enable = lib.mkDefault true;
      gtk.enable = lib.mkDefault true;
      x11.enable = lib.mkDefault true;
      name = "breeze_cursors";
      size = 24;
      package = pkgs.kdePackages.breeze;
    };

    # home.pointerCursor only manages one theme, so expose the hyprcursor theme
    # manually on the standard ~/.local/share/icons search path.
    xdg.dataFile."icons/rose-pine-hyprcursor".source =
      "${pkgs.rose-pine-hyprcursor}/share/icons/rose-pine-hyprcursor";

    # Qt uses the GTK3 platform theme, so Qt apps follow the GTK theme from
    # modules/theme.nix.
    qt = {
      enable = lib.mkDefault true;
      platformTheme.name = "gtk3";
    };

    # Hyprshade configuration
    xdg.configFile."hypr/hyprshade.toml".text = ''
      [[shades]]
      name = "blue-light-filter"
      start_time = 21:00:00
      end_time = 07:00:00
      		'';
    # hyprscratch reads this at daemon start. The pad is defined here
    # rather than inline on the bind so the daemon knows every pad up
    # front; inline pads are only learned on first use, which would matter
    # if cycling or more pads are added later.
    xdg.configFile."hypr/hyprscratch.conf".text = ''
      daemon_options = clean

      term {
        # `class` and `title` set the same identity, matching initialTitle or
        # initialClass; `title` drops `class`. The suffix avoids matching a
        # stray window.
        class = hyprscratch-term-b20476
        command = ${pkgs.kitty}/bin/kitty --title "Scratchpad Terminal" --class hyprscratch-term-b20476
        rules = size monitor_w*0.6 monitor_h*0.6
      }

      # The magic special workspace is a handle only (no command, so
      # hyprscratch never spawns into it). `title` is the matcher for capturing
      # a window from the active workspace when the pad is empty; SUPER+S
      # toggles special:magic, and windows moved in with SUPER+SHIFT+S ride
      # along.
      magic {
        title = magic
        options = special
      }
    '';

    # Systemd service unit
    systemd.user.services.hyprshade = {
      Unit = {
        Description = "Apply screen filter";
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.hyprshade}/bin/hyprshade auto";
      };
    };
    # Systemd timer unit
    systemd.user.timers.hyprshade = {
      Unit = {
        Description = "Apply screen filter on a schedule";
      };
      Timer = {
        OnCalendar = [
          "21:00:00"
          "07:00:00"
        ];
      };
      Install.WantedBy = [ "timers.target" ];
    };

    # Polkit authentication agent. Replicates the unit shipped at
    # ${pkgs.hyprpolkitagent}/share/systemd/user/hyprpolkitagent.service
    # so HM owns the install link instead of relying on the package's.
    systemd.user.services.hyprpolkitagent = {
      Unit = {
        Description = "Hyprland Polkit Authentication Agent";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
        Slice = "session.slice";
        TimeoutStopSec = "5sec";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Yakuake-like terminal pad daemon. `init` runs in the foreground and
    # kills a stale daemon by socket, so no ExecStartPre is needed.
    # Restart=on-failure keeps a deliberate `hyprscratch kill` (exit 0) quit
    # while reviving crashes; config and package-path changes both restart via
    # X-Restart-Triggers/sd-switch.
    #
    # The socket path is fixed (/tmp/hyprscratch/hyprscratch.sock), so a second
    # `hyprscratch init` displaces this daemon. To try a config, let the unit
    # restart rather than running a rival.
    systemd.user.services.hyprscratch = {
      Unit = {
        Description = "hyprscratch scratchpad daemon";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
        StartLimitIntervalSec = 0;
      };
      Service = {
        ExecStart = "${hyprscratch}/bin/hyprscratch init";
        Restart = "on-failure";
        RestartSec = 5;
        Slice = "session.slice";
        X-Restart-Triggers = [ "${config.xdg.configFile."hypr/hyprscratch.conf".source}" ];
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Tray applets are units, not exec-once entries, so systemd supervises them.
    # eww owns org.kde.StatusNotifierWatcher: each applet is PartOf eww-daemon
    # and after eww-bars so a daemon restart takes it too. Restart=on-failure
    # keeps a tray "quit" (exit 0) deliberate; the leading `-` on ExecStartPre
    # tolerates nothing to kill. StartLimitIntervalSec=0 avoids a session-long
    # failed latch; RestartSec=5 already stays under the default burst.
    systemd.user.services.nm-applet = {
      Unit = {
        Description = "NetworkManager applet";
        PartOf = [
          "graphical-session.target"
          "eww-daemon.service"
        ];
        After = [
          "graphical-session.target"
          "eww-daemon.service"
          "eww-bars.service"
        ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
        StartLimitIntervalSec = 0;
      };
      Service = {
        ExecStartPre = "-${pkgs.procps}/bin/pkill -f ^nm-applet";
        ExecStart = "${pkgs.networkmanagerapplet}/bin/nm-applet --indicator";
        Restart = "on-failure";
        RestartSec = 5;
        Slice = "session.slice";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Blueman applet via the HM module (package and unit from one place).
    # systemdTargets wires PartOf/After/WantedBy; eww-daemon keeps the applet
    # from outliving the tray host, and eww-bars is added separately because
    # the module cannot name it. ExecStartPre matches the wrapper's command
    # line.
    services.blueman-applet = {
      enable = lib.mkDefault true;
      systemdTargets = [
        "graphical-session.target"
        "eww-daemon.service"
      ];
    };
    systemd.user.services.blueman-applet = lib.mkIf config.services.blueman-applet.enable {
      Unit = {
        After = [ "eww-bars.service" ];
        StartLimitIntervalSec = 0;
      };
      Service = {
        ExecStartPre = "-${pkgs.procps}/bin/pkill -f blueman-applet-wrapped";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };

    # The notification daemon is a unit too; the module supplies the package,
    # the D-Bus type and Restart=on-failure. It has no tray item, so it does
    # not need the eww coupling.
    services.swaync.enable = lib.mkDefault true;

    # eww's daemon, supervised because `eww open` forks a second daemon
    # whenever it cannot reach the first, producing duplicate bars.
    # `--no-daemonize` makes systemd own its lifetime; eww-bars is PartOf it so
    # it reopens on restart. Restart this unit for a full config reload: the
    # daemon holds its parsed config in memory and KillMode=control-group takes
    # its listeners too.
    #
    # RestartSec=5 stays out of the default start limit (5 per 10s) during cold
    # boot and logout races, where `eww daemon` fails fast because the
    # compositor is unreachable; HYPRLAND_INSTANCE_SIGNATURE outlives Hyprland
    # in the user manager, so ConditionEnvironment does not filter those out.
    # StartLimitIntervalSec=0 is a backstop if RestartSec drops.
    #
    # PATH is inherited so deflisten's bare tool names resolve; only
    # interpreters and ripgrep are pinned in ewwScripts.
    systemd.user.services.eww-daemon = {
      Unit = {
        Description = "eww widget daemon";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
        StartLimitIntervalSec = 0;
        # Pull bars up alongside the daemon: other edges only point bars ->
        # daemon, so stopping the daemon leaves eww-bars inactive
        # (Result=success, so not in --failed) and a later start would not
        # bring it back.
        Wants = [ "eww-bars.service" ];
      };
      Service = {
        # Kill any stray daemon before starting: a leftover from a prior
        # generation serves the old widget tree. `-` tolerates a fresh login;
        # a wedged daemon that ignores IPC can only be rebound over, so this is
        # a courtesy for strays while cgroup teardown handles this unit's own.
        ExecStartPre = "-${pkgs.eww}/bin/eww kill";
        ExecStart = "${pkgs.eww}/bin/eww daemon --no-daemonize";
        Slice = "session.slice";
        Restart = "always";
        RestartSec = 5;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # One eww bar per connected monitor, re-synced on hotplug; a user unit so
    # it restarts on failure and stops cleanly on logout. Hyprland's first
    # exec-once exports HYPRLAND_INSTANCE_SIGNATURE to the user environment, so
    # the script's socket2 path resolves.
    systemd.user.services.eww-bars = {
      Unit = {
        Description = "Open an eww bar on each connected monitor";
        # Reopen bars against a fresh daemon: PartOf propagates restart, After
        # only orders startup. Requires= is omitted because it propagates
        # restart too but adds a failure mode: when the daemon hits its start
        # limit, the dependent is refused and lands inactive with
        # Result=success, not shown as failed, and its start job bypasses
        # RestartSec.
        PartOf = [
          "graphical-session.target"
          "eww-daemon.service"
        ];
        After = [
          "graphical-session.target"
          "eww-daemon.service"
        ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
        # Backstop like on the daemon: latching failed would be worse here
        # because a broken widget tree fails every start and fixing the yuck
        # changes no unit text for sd-switch; journal looping is visible and
        # self-clearing.
        StartLimitIntervalSec = 0;
        # Restart sync-bars when the scripts path changes. A scripts edit
        # repoints the shared HM files dir, tripping eww's filewatch
        # (.yuck/.scss/.css reload), but sync-bars is this unit's ExecStart and
        # no reload reaches it. sd-switch acts on any non-ignored key;
        # X-Reload-Triggers is wrong because this unit is CanReload=no. Scripts
        # only: eww.scss varies per specialisation and would fire on every
        # darkman switch.
        X-Restart-Triggers = [ "${config.xdg.configFile."eww/scripts".source}" ];
      };
      Service = {
        ExecStart = "${pkgs.bash}/bin/bash ${config.xdg.configHome}/eww/scripts/sync-bars";
        Slice = "session.slice";
        # "always" because the socat tail exits 0 when Hyprland's socket closes,
        # and running sync-bars again is the recovery when the daemon stays
        # unreachable; a real session-end stop is not a restart.
        Restart = "always";
        # Match the daemon's 5s: a config that loads without a bar widget fails
        # at `eww open` immediately, and 2s spacing would start five times in
        # ten seconds, hitting the default burst. 5s stays under it, leaving
        # StartLimitIntervalSec=0 as the backstop.
        RestartSec = 5;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Bar program. Hard dependency: the custom eww units above invoke pkgs.eww
    # directly, so disabling the native option would not disable them.
    programs.eww = {
      enable = true;
      package = pkgs.eww;
      # Don't use configDir: it makes ~/.config/eww a symlink to a
      # generation-specific store path, which changes eww-server's
      # socket name on every switch and breaks `eww reload`. Use
      # per-file xdg.configFile entries so ~/.config/eww stays a
      # real directory with a stable realpath.
    };

    xdg.configFile = {
      "eww/bar.yuck".source = ../../files/eww/bar.yuck;
      "eww/clock.yuck".source = ../../files/eww/clock.yuck;
      "eww/controls.yuck".source = ../../files/eww/controls.yuck;
      "eww/eww.yuck".source = ../../files/eww/eww.yuck;
      "eww/hyprland.yuck".source = ../../files/eww/hyprland.yuck;
      "eww/system.yuck".source = ../../files/eww/system.yuck;
      "eww/scripts".source = ewwScripts;
      "eww/eww.scss".text = import ../../files/eww/eww.scss.nix { inherit (config.theme) palette; };
    };

    # Lock screen program. Hard dependency: hypridle invokes hyprlock directly
    # and the lock screen config lives here.
    programs.hyprlock = {
      enable = true;

      # https://wiki.hyprland.org/Hypr-Ecosystem/hyprlock/
      settings = {
        general = {
          ignore_empty_input = true;
        };

        # Explicit fadeIn/fadeOut. Hyprlock only registers the
        # `linear` bezier in its AnimationManager, so the global
        # default ("default") falls back to a no-op and fades warp
        # instantly. Pin fadeIn/fadeOut to `linear` so the speed
        # (deciseconds) actually applies. 10 = ~1s.
        animations = {
          enabled = true;
          animation = [
            "fadeIn, 1, 10, linear"
            "fadeOut, 1, 2, linear"
          ];
        };

        background = [
          {
            monitor = "";
            path = "screenshot";

            blur_passes = 3;
            blur_size = 3;
            noise = 0.0117;

            # `color` is only a fallback: with a path or screenshot hyprlock
            # draws the image and never composites the color over it. A tint
            # would need a second, path-less background block.
          }
        ];

        shape = [
          {
            monitor = "";
            size = "360, 60";
            color = "rgba(17, 17, 17, 1.0)";
            rounding = -1;
            border_size = 8;
            border_color = "rgba(0, 207, 230, 1.0)";
            rotate = 0;
            xray = false; # if true, make a "hole" in the background (rectangle of specified size, no rotation)

            position = "0, 20";
            halign = "center";
            valign = "center";
          }
        ];

        label = [
          {
            monitor = "";
            text = "$TIME";
            text_align = "center";
            color = "rgb(eceff4)";
            shadow_passes = 3;
            shadow_color = "rgba(46, 52, 64, 1.0)";
            font_size = 30;

            position = "0, 140";
            halign = "center";
            valign = "center";
          }
          {
            monitor = "";
            text = "Hi there, $USER";
            text_align = "center"; # center/right or any value for default left. multi-line text alignment inside label container
            color = "rgba(200, 200, 200, 1.0)";
            font_size = 25;
            font_family = "Noto Sans";

            position = "0, 20";
            halign = "center";
            valign = "center";
          }
          {
            # Show fail reason and number of attempts under input field
            monitor = "";
            text = "$FAIL $ATTEMPTS[]";
            text_align = "center"; # center/right or any value for default left. multi-line text alignment inside label container
            color = "rgba(191, 97, 106, 1.0)";
            shadow_passes = 3;
            shadow_color = "rgba(46, 52, 64, 1.0)";
            font_size = 20;
            font_family = "Noto Sans";

            position = "0, -180";
            halign = "center";
            valign = "center";
          }
        ];

        input-field = [
          {
            monitor = "";
            size = "200, 50";
            outline_thickness = 3;
            dots_size = 0.33; # Scale of input-field height, 0.2 - 0.8
            dots_spacing = 0.15; # Scale of dots' absolute size, 0.0 - 1.0
            dots_center = false;
            dots_rounding = -1; # -1 default circle, -2 follow input-field rounding
            outer_color = "rgb(151515)";
            inner_color = "rgb(200, 200, 200)";
            font_color = "rgb(10, 10, 10)";
            fade_on_empty = true;
            fade_timeout = 1000; # Milliseconds before fade_on_empty is triggered.
            placeholder_text = "<i>Input Password...</i>"; # Text rendered in the input box when it's empty.
            hide_input = false;
            rounding = -1; # -1 means complete rounding (circle/oval)
            check_color = "rgb(204, 136, 34)";
            fail_color = "rgb(204, 34, 34)"; # if authentication failed, changes outer_color and fail message color
            fail_text = "<i>$FAIL <b>($ATTEMPTS)</b></i>"; # can be set to empty
            capslock_color = -1;
            numlock_color = -1;
            bothlock_color = -1; # when both locks are active. -1 means don't change outer color (same for above)
            invert_numlock = false; # change color if numlock is off
            swap_font_color = false; # see below

            position = "0, -80";
            halign = "center";
            valign = "center";
          }
        ];
      };
    };
    ## Needs pam access in system config for unlocking
    # Otherwise, it will not unlock
    # security.pam.services.swaylock = {};
    ## Swaylock blue filter files
    xdg.configFile."swaylock/effect-blue-filter".source = ../../files/swaylock/effect-blue-filter;

    # Swayidle
    services.hypridle =
      let
        # hyprctl dispatch evaluates its argument as Lua under a lua config, so
        # the old "dispatch dpms off" is a syntax error. hypridle runs these
        # values through sh, so the single quotes reach hyprctl intact.
        dpms = action: "${pkgs.hyprland}/bin/hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
      in
      {
        enable = lib.mkDefault true;

        # https://wiki.hyprland.org/Hypr-Ecosystem/hypridle/
        settings = {
          general = {
            lock_cmd = "${pkgs.procps}/bin/pgrep -x hyprlock || ${pkgs.hyprlock}/bin/hyprlock"; # Avoid starting multiple hyprlock instances
            before_sleep_cmd = "loginctl lock-session"; # Lock before suspend
            after_sleep_cmd = "${dpms "on"}"; # To avoid having to press a key twice to turn on the display
          };

          # Dim the screen 30s before the lock fires (warning)
          listener = [
            {
              timeout = 270; # 4.5 min (30s before lock at 300s)
              # Set monitor backlight to log
              on-timeout = "${pkgs.brightnessctl}/bin/brightnessctl --save set 10% -e";
              # Restore monitor backlight
              on-resume = "${pkgs.brightnessctl}/bin/brightnessctl --restore";
            }

            {
              timeout = 300; # 5 min
              # Launch hyprlock directly (not via loginctl) so --grace 5 gives
              # 5s where input dismisses it without a password. Manual lock and
              # suspend use lock_cmd with no flag, so they require the password
              # immediately (CLI default 0).
              on-timeout = "${pkgs.procps}/bin/pgrep -x hyprlock || ${pkgs.hyprlock}/bin/hyprlock --grace 5";
            }

            {
              timeout = 10; # Seconds after last interaction
              on-timeout = "${pkgs.procps}/bin/pgrep -x hyprlock && ${dpms "off"}"; # Turn off screen if locked
              on-resume = "${dpms "on"}"; # Screen on
            }

            {
              timeout = 310; # Seconds after lock
              on-timeout = "${pkgs.procps}/bin/pgrep -x hyprlock && ${dpms "off"}"; # Turn off screen if locked
              on-resume = "${dpms "on"}"; # Screen on
            }

            # {
            # 	timeout = 1800;      # 30 min
            # 	on-timeout = "${pkgs.systemd}/bin/systemctl suspend"; # Suspend PC
            # }
          ];
        };
      };
  };
}
