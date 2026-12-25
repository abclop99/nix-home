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

  # eww's scripts with their interpreters resolved to store paths. The sources
  # are not executable and every call site names an interpreter, so this sets
  # the exec bit too; get-brightness is then invoked as ./scripts/get-brightness
  # and needs no python3 on PATH. The bash call sites are unaffected either way,
  # since `bash foo` ignores foo's shebang.
  #
  # This output's hash moves whenever python3 or bash does, so a nixpkgs bump
  # now also fires eww-bars' X-Restart-Triggers. Harmless, but it shows up in
  # the journal.
  ewwScripts =
    pkgs.runCommand "eww-scripts"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.bash
        ];
      }
      ''
        		cp -r ${../files/eww/scripts} $out
        		chmod -R u+w $out
        		chmod +x $out/*
        		patchShebangs $out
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
    default = true;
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
      # what eww's scripts need: get-sound-info also uses rg, which works
      # only because ripgrep sits in cliTools (modules/packages.nix). Nor is
      # everything here a script dependency -- brightnessctl is called from
      # controls.yuck's :onchange. Interpreters are not here either:
      # ewwScripts bakes those into each script's shebang, so nothing
      # resolves python3 from PATH -- even though modules/packages.nix does
      # put it there, for an unrelated reason.
      jaq
      socat
      pamixer # Volume info and control
      pulseaudio # pactl subscribe
      # brightnessctl # Brightness control
      newBrightnessctl # New brightnessctl from GitHub
      hyprscratch # Yakuake-like terminal pad; config in hypr/hyprscratch.conf
    ];

    # Hyprland itself
    wayland.windowManager.hyprland = {
      enable = true;
      # Hyprland only uses Lua now
      configType = "lua";
      xwayland.enable = true;

      plugins = with pkgs; [
        # i3/sway like layout
        hyprlandPlugins.hy3
      ];

      settings = {
        # Program paths are Lua locals in the generated file (configType is
        # "lua", which has no `$var` indirection). The bar is not here: it runs
        # as the eww-daemon and eww-bars user units below. When the launcher
        # module is enabled, $menu is walker, resolved through
        # modules/launcher.nix's service package so the bind and the resident
        # service are the same build.
        terminal = {
          _var = "${pkgs.kitty}/bin/kitty";
        };
        lock = {
          _var = "${pkgs.systemd}/bin/loginctl lock-session";
        };

        # Environment. Each entry is hl.env(name, value).
        env = [
          # "LIBVA_DRIVER_NAME,nvidia"
          # "XDG_SESSION_TYPE,wayland"
          # WLR_NO_HARDWARE_CURSORS was set here and did nothing: Hyprland
          # dropped wlroots at 0.42, and this closure holds no wlroots
          # derivation at all, so nothing could ever have read it. Software
          # cursors are in force regardless, via `cursor:no_hardware_cursors`
          # at its default of Auto — AGENTS.md carries the mechanism, and what
          # forcing it to 0 would and would not settle.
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
          # GTK derives its Xft DPI from the org.gnome.desktop.interface
          # GSettings schema (text-scaling-factor). That schema ships in
          # gsettings-desktop-schemas, which is on NO XDG_DATA_DIRS entry here
          # (neither /run/current-system/sw nor the HM profile expose a
          # share/glib-2.0/schemas), so GTK never sets xft-dpi and
          # gdk_screen_get_resolution() keeps its "unset" sentinel of -1.
          # Firefox converts the system font's *point* size to pixels with
          # `pt * dpi / 72`, so a -1 DPI yields a NEGATIVE font size (10pt ->
          # -0.138889px) and every chrome label — tab titles, URL bar, menus —
          # renders as nothing. Page content is unaffected (CSS px), as are
          # icons, which is why the browser otherwise looks fine.
          #
          # gtk3's own schema dir is listed alongside it because
          # org.gtk.Settings.FileChooser lives there, NOT in
          # gsettings-desktop-schemas — and a missing schema is a fatal
          # g_error(), so GTK3's in-process file chooser aborts the whole
          # app rather than degrading. That is what crashed Firefox on every
          # download; see modules/firefox.nix. Apps wrapped by wrapGAppsHook
          # (chromium, xdg-desktop-portal-gtk) carry their own copies and were
          # never affected, which is what made this look Firefox-specific.
          #
          # GSETTINGS_SCHEMA_DIR is colon-separated and additive (searched
          # alongside XDG_DATA_DIRS), so this only adds the missing schemas
          # without hiding any other app's.
          {
            _args = [
              "GSETTINGS_SCHEMA_DIR"
              schemaDirs
            ];
          }
        ];

        monitor = [
          # Laptop display
          {
            output = "eDP-1"; # 1920 / 1.2 = 1600
            mode = "preferred";
            position = "0x0";
            scale = "1.2";
          }
          {
            output = "desc:LG Electronics LG FHD 0x01010101";
            mode = "preferred";
            position = "1600x-360";
            scale = "1.0";
          }
          # Xiaomi Mi Monitor, on the mini-DisplayPort. 3840 / 1.5 = 2560 and
          # 2160 / 1.5 = 1440, so the logical size is the same 2560x1440 this
          # ran at before — only the pixel density changes. y = 900 - 1440 =
          # -540 bottom-aligns it with the laptop (eDP-1 is 1920x1080 at scale
          # 1.2 -> 1600x900 logical, at 0x0).
          #
          # The mode is spelled out rather than left as `preferred` for
          # explicitness, not because the two differ here: a scale of 1.5
          # only means something against a known 3840x2160, and on this
          # connector both forms pick the same mode. (AGENTS.md covers how
          # to check which mode an EDID prefers, and what actually makes
          # the obvious way work.)
          #
          # This rule is keyed by `desc:`, so it follows the monitor onto
          # ANY connector — but the mode is now the port-dependent half,
          # and that is a real loss against the 2560x1440@59.95 it
          # replaced, which both connectors offered. The dump from the
          # previous one (DP-4) had no 4K@60 at all, and Hyprland matches
          # nearest with resolution ranked above refresh, so there this
          # would settle on 4K@29.97 rather than fall back to 1440p@60 —
          # silently, because a mode miss raises no config error and the
          # DEBUG line that would say so is suppressed by the default
          # `debug:disable_logs`. The blast radius is refresh, NOT layout:
          # 3840/1.5 is still 2560, so the logical size and the -540
          # alignment above both survive and all you lose is 60 Hz.
          # Re-check the mode if it ever moves ports.
          #
          # Deliberately NOT asserted: why the two connectors advertised
          # different modes. It is not a plain link ceiling — a narrower
          # link can only prune, yet DP-4 offered 4K@25 and 4K@23.98 that
          # DP-3 does not, so the lists are not nested and the sink's own
          # EDID must have differed. Which physical socket DP-4 is was
          # never determined either.
          {
            output = "desc:Xiaomi Corporation Mi Monitor 6732000000074";
            mode = "3840x2160@60";
            position = "1600x-540";
            scale = "1.5";
          }
          # Default, any random monitor connected. Automatically placed to the right
          {
            output = "";
            mode = "preferred";
            position = "auto";
            scale = 1;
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
            # between Latte and Frappe -- which the stock cyan-to-green
            # cannot, its hexes having been picked against a dark
            # background only.
            #
            # mauve -> blue rather than a translation of the stock
            # cyan-to-green (which would be teal -> green): the pair is
            # the more recognisably Catppuccin one, and the accents keep
            # their own lightness spread in both flavours. The contrast
            # rules elsewhere in this repo do not apply -- they are about
            # text against `base`, and a border is judged against the
            # wallpaper behind it.
            #
            # Inactive is surface1, a step up from the window background,
            # so an unfocused border reads as present but subordinate.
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

            # Frappe's is the conventional dark drop, at the compiled
            # defaults, written out so the two flavours sit side by side.
            #
            # Latte's is a pale rim in `base`, doing a different job. A
            # border can't glow on Latte: the window is L 0.958 (OKLCH),
            # and of saturated sRGB only pure yellow is lighter. So a
            # dark accent has near-white on one side and a dark
            # wallpaper on the other -- the polarity flips across 2px,
            # and it reads as neither. `base` outside the border too
            # gives it light on both sides, Frappe's geometry mirrored:
            # the accent then sits ~0.40 L from each neighbour, against
            # Frappe's ~0.44. Range and alpha are the smallest that
            # still register; only the first pixel or two outside the
            # border has to be light.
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
            # Keyboard layout
            kb_layout = "us,apl";
            kb_variant = "norman,";
            kb_options = "eurosign:e, caps:escape, grp:switch";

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
          (mkBind {
            key = "L";
            dsp = "hl.dsp.exec_cmd(lock)";
          })

          ## Keybinds for window managment
          # Close window
          (mkBind {
            mods = "SHIFT";
            key = "Q";
            dsp = "hl.dsp.window.close()";
          })
          # Toggle fullscreen. True fullscreen (state 2): fills the whole
          # output and covers the bar, where the maximise state (1) stops at the
          # bar's reserved strut. This bind only ever uses fullscreen; it does
          # not touch maximise.
          #
          # `action` is spelled out because leaving it off reads wrong. It
          # defaults to "toggle", so `{ mode = "fullscreen" }` alone means
          # "toggle the fullscreen flag", not "become fullscreen" -- the same
          # default that made the pre-migration hyprlang `fullscreen, 0` a
          # toggle too. "set" and "unset" are the state-setting forms.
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

          # Special workspace (scratchpad), managed by hyprscratch: the pad
          # is defined in hypr/hyprscratch.conf and `toggle magic` works on
          # special:magic. hyprscratch's dispatcher adds the "special:"
          # prefix itself. The move bind below still needs the full
          # "special:magic" because window.move takes a workspace selector.
          # A window in the pad is flipped; an empty pad captures a window
          # matching `title` from the active workspace, and with no command
          # to spawn, an otherwise empty pad just shows or hides.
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
        ++ lib.optionals config.modules.wallpaper.enable [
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
          # TODO: Allow fullscreen for P-i-P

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

      # `hl.exec_cmd` runs immediately (the old `exec`). The `hl.on` startup
      # hook is unused now: the tray applets and swaync are user units.
      extraConfig = ''
        -- Run on every config reload
        hl.exec_cmd("${pkgs.hyprshade}/bin/hyprshade auto")
      '';

      # Extra Lua files under ~/.config/hypr; attribute names are Lua module
      # names, and each gets a require(...) added to the generated
      # hyprland.lua. Empty for now — use this instead of xdg.configFile plus
      # a hand-written require in extraConfig when helper code grows.
      extraLuaFiles = { };
    };

    # Cursors
    # XCursor: real Breeze (used by XWayland clients and anything querying XCursor).
    # Hyprcursor: rose-pine-hyprcursor — wired up below via Hyprland env + the
    # xdg.dataFile symlink so libhyprcursor finds it. (No hyprcursor-format
    # Breeze exists; rose-pine cursors are Breeze-derived and visually similar.)
    home.pointerCursor = {
      enable = true;
      gtk.enable = true;
      x11.enable = true;
      name = "breeze_cursors";
      size = 24;
      package = pkgs.kdePackages.breeze;
    };

    # home.pointerCursor only manages one theme, so expose the hyprcursor theme
    # manually on the standard ~/.local/share/icons search path.
    xdg.dataFile."icons/rose-pine-hyprcursor".source =
      "${pkgs.rose-pine-hyprcursor}/share/icons/rose-pine-hyprcursor";

    # Theme (GTK theme + dconf color-scheme live in modules/theme.nix)
    qt = {
      enable = true;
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

      # The magic special workspace, managed as a handle only: no command,
      # so hyprscratch never spawns into it. The pad is found by this
      # workspace name, so SUPER+S toggles whatever is in special:magic.
      # `title` is still the matcher for what to capture from the active
      # workspace when the pad is empty; with no command and nothing
      # matching, SUPER+S just shows or hides the empty workspace.
      # Windows moved in with SUPER+SHIFT+S ride along.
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
    # kills a stale daemon by its socket, so the unit needs no ExecStartPre.
    # Restart=on-failure: a deliberate `hyprscratch kill` exits 0 and stays
    # quit; a crash comes back. The config source is a restart trigger so
    # editing the pad definition restarts the daemon with the new one.
    #
    # ExecStart can move when the flake input advances (the store path
    # names the package's hash). That is a unit-text change, so sd-switch
    # restarts the daemon on its own rather than waiting for the config
    # trigger.
    #
    # The socket is always /tmp/hyprscratch/hyprscratch.sock -- a fixed path,
    # not derived from the config like eww's, so a second `hyprscratch init`
    # run to try a config binds the same name and the unit's daemon, finding
    # itself displaced, exits. Testing a config means letting this daemon
    # restart with it, not running a rival.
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

    # Tray applets used to be exec-once entries, which put them in the session
    # scope where systemd could neither see nor restart them. They are units
    # now. eww owns org.kde.StatusNotifierWatcher, so each applet is PartOf
    # eww-daemon and ordered after eww-bars: a daemon restart must take the
    # applets with it, otherwise they keep running with no tray to register
    # against. Restart=on-failure, not always: quitting from the tray exits 0
    # and is a deliberate "not now". ExecStartPre claims the process from a
    # pre-unit copy on the first switch; on a normal start there is nothing to
    # kill, hence the leading `-`.
    #
    # StartLimitIntervalSec=0 matches the eww-daemon reasoning: a crash loop
    # should not latch the unit for the rest of the session. RestartSec=5 is
    # long enough that the default burst cannot be reached anyway.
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

    # This also fixes a fresh-login bug: the old exec line pointed at
    # ${pkgs.keepassxc}/bin/keepassc, which the package does not ship, so
    # nothing started KeePassXC after a login.
    systemd.user.services.keepassxc = {
      Unit = {
        Description = "KeePassXC";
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
        ExecStartPre = "-${pkgs.procps}/bin/pkill -f /bin/keepassxc";
        ExecStart = "${pkgs.keepassxc}/bin/keepassxc";
        Restart = "on-failure";
        RestartSec = 5;
        Slice = "session.slice";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.services.antimicrox = {
      Unit = {
        Description = "AntiMicroX";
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
        ExecStartPre = "-${pkgs.procps}/bin/pkill -f /bin/antimicrox";
        ExecStart = "${pkgs.antimicrox}/bin/antimicrox --tray";
        Restart = "on-failure";
        RestartSec = 5;
        Slice = "session.slice";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Blueman's applet, using the HM module so the package and unit come from
    # one place. systemdTargets feeds PartOf/After/WantedBy together, which is
    # why eww-daemon is in the list: the applet must not outlive the tray host.
    # The module has no restart policy, and its After list cannot name
    # eww-bars separately, so both are added here. The ExecStartPre matches the
    # wrapper's command line; the process itself is `python`.
    services.blueman-applet = {
      enable = true;
      systemdTargets = [
        "graphical-session.target"
        "eww-daemon.service"
      ];
    };
    systemd.user.services.blueman-applet = {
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
    services.swaync.enable = true;

    # eww's daemon, supervised. It used to start as a side effect of the first
    # `eww open` in sync-bars, which left nothing watching it: this unit's Main
    # PID was the script, so systemd saw a healthy unit while a dead daemon
    # took every bar with it, and nothing recovered until the next hotplug.
    # The worse half is that `eww open` starts a daemon whenever it cannot
    # *reach* one, so a daemon that was merely busy got a second forked
    # alongside it -- the newcomer rebound the socket and the original kept
    # drawing a full set of bars that `eww active-windows` could no longer see
    # or close, which is how every monitor ended up with two. Owning the
    # lifetime here settles "is the daemon alive" by process supervision
    # instead of over the very IPC that had broken, and lets sync-bars refuse to
    # start one at all -- it passes --no-daemonize, which is only safe because
    # this unit guarantees the daemon exists.
    #
    # This is the unit to restart for a full config reload -- a daemon holds
    # its config parsed in memory, and systemd's default KillMode of
    # control-group takes it down along with the listeners it spawned.
    # eww-bars is PartOf it, so it comes too and reopens the bars.
    #
    # RestartSec=5, with StartLimitIntervalSec=0 behind it. `eww daemon` exits 1
    # in ~40ms with "Failed to initialize GTK" whenever the compositor is not
    # reachable -- a logout race, or a cold boot this unit wins -- and at 2s
    # spacing a run of that walks into the default burst of 5 per 10s, which
    # latches the unit `failed` for the rest of the session with nothing to
    # restart it. ConditionEnvironment is no help: HYPRLAND_INSTANCE_SIGNATURE
    # outlives Hyprland in the user manager's environment, so the condition
    # still passes.
    #
    # At 5s the count cannot reach the burst before the 10s window resets, so
    # the limit is already out of reach and StartLimitIntervalSec=0 is a
    # backstop rather than the thing doing the work -- kept so that lowering
    # RestartSec later cannot quietly restore a session-long silent latch. It
    # is not free: a *propagated* restart bypasses RestartSec entirely, and with
    # the limit switched off nothing else brakes such a loop. What keeps
    # sync-bars off it is the 10-13s its retries take before it asks for a
    # restart.
    #
    # PATH is deliberately inherited from the user manager (which carries the
    # HM profile) rather than pinned. eww launches its own deflisten commands
    # as `bash ./scripts/...`, and those shell out to a shifting set of tools --
    # pinning PATH would mean enumerating every one and keeping that list in
    # sync, silently breaking a widget as soon as one is added. The runtime
    # tools group in home.packages is not that inventory either, and says so.
    # Interpreters are the exception and are pinned, in ewwScripts: one per
    # script, resolved automatically, so there is no list to keep in sync and
    # python3 need not be on PATH at all.
    systemd.user.services.eww-daemon = {
      Unit = {
        Description = "eww widget daemon";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
        StartLimitIntervalSec = 0;
        # Pull the bars up alongside the daemon. Every other edge between these
        # two points bars -> daemon, so nothing propagates a *start* downward:
        # `systemctl stop eww-daemon` leaves eww-bars `inactive` with
        # Result=success -- invisible to `systemctl --failed` -- and a later
        # `start eww-daemon` would not bring it back. `restart` was always fine;
        # it is stop-then-start that stranded it.
        Wants = [ "eww-bars.service" ];
      };
      Service = {
        # Kill any daemon this unit doesn't own before starting. A daemon
        # holds its config parsed in memory, so one left over from a
        # previous generation (or from the pre-unit exec-once) would serve
        # the *old* widget tree. `-` because there is nothing to kill on a
        # fresh login. This only reaches strays that still answer IPC --
        # against a wedged one it fails and `eww daemon` rebinds the socket
        # over the top, orphaning it, so this is a courtesy rather than a
        # guarantee; for the unit's own daemon the cgroup teardown does it.
        ExecStartPre = "-${pkgs.eww}/bin/eww kill";
        ExecStart = "${pkgs.eww}/bin/eww daemon --no-daemonize";
        Slice = "session.slice";
        Restart = "always";
        RestartSec = 5;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # One eww bar per connected monitor, re-synced on hotplug. A user unit
    # rather than an exec-once so it restarts on failure and stops cleanly on
    # logout.
    #
    # Hyprland's first exec-once hands HYPRLAND_INSTANCE_SIGNATURE to the
    # systemd user environment via dbus-update-activation-environment before
    # it starts the session target, so the script's socket2 path resolves.
    systemd.user.services.eww-bars = {
      Unit = {
        Description = "Open an eww bar on each connected monitor";
        # A fresh daemon has no windows open, so the bars have to be
        # reopened against it. PartOf propagates a *restart* and not merely
        # a stop, which is what makes that automatic. After only orders the
        # start and settles nothing here.
        #
        # Requires= is deliberately absent. It propagates a restart just as
        # PartOf does, so it adds no reach -- but it does add a failure mode:
        # when the daemon exhausts a start limit, a Requires= dependent's start
        # job is refused and it lands `inactive` with Result=success, absent
        # from `systemctl --failed` and looking like a clean exit. Its
        # immediate start job also bypasses RestartSec and spends one of the
        # daemon's tries.
        PartOf = [
          "graphical-session.target"
          "eww-daemon.service"
        ];
        After = [
          "graphical-session.target"
          "eww-daemon.service"
        ];
        ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
        # As on the daemon, and a backstop for the same reason once RestartSec
        # matches. Latching `failed` would be the worse failure here: a broken
        # widget tree fails every start, and nothing would recover it, because
        # fixing the yuck changes no unit text for sd-switch to act on. Looping
        # in the journal is visible and self-clearing instead -- eww's filewatch
        # reloads the daemon, and the next restart of this unit then succeeds.
        StartLimitIntervalSec = 0;
        # The gap this closes is sync-bars, not the listeners. Every file in
        # ~/.config/eww is a symlink into one aggregate home-manager-files
        # derivation, so a scripts-only edit repoints eww.scss and the yuck as
        # well; eww's filewatch only matches paths ending .yuck/.scss/.css, so
        # that repoint is precisely what trips it, and a reload calls stop_all()
        # on the script vars before re-initialising, respawning every deflisten
        # child. Verified with a comment-only script edit whose rendered scss and
        # yuck were byte-identical: every listener took a new PID while the
        # daemon kept its own.
        # sync-bars is this unit's ExecStart rather than something eww launches,
        # so no reload can touch it -- it held one PID across every such switch.
        # Since the split this restart no longer reaches the daemon, so a changed
        # *listener* script is picked up only by eww's filewatch above; this
        # trigger covers sync-bars itself. Before it, the restart went through
        # ExecStartPre=-eww kill and this cgroup and forced a re-parse too.
        # Naming the scripts path here covers it, and makes the restart
        # guaranteed rather than a side effect of how HM bundles files.
        # sd-switch acts because the field is not on its ignore list: Description
        # and Documentation are ignored, every other key is significant whether
        # X-prefixed or not. X-Reload-Triggers would be actively wrong -- it
        # selects the reload path, and this unit is CanReload=no.
        # Tracked files only: an untracked new script neither deploys nor
        # triggers, and is not even reported dirty. Scripts only, deliberately --
        # the scss is generated per specialisation, so including it would fire
        # this on every darkman transition.
        X-Restart-Triggers = [ "${config.xdg.configFile."eww/scripts".source}" ];
      };
      Service = {
        ExecStart = "${pkgs.bash}/bin/bash ${config.xdg.configHome}/eww/scripts/sync-bars";
        Slice = "session.slice";
        # "always", not "on-failure": the script's socat tail exits 0 when
        # the Hyprland socket closes, which would otherwise leave the unit
        # inactive with nothing reconciling. It also covers the script
        # exiting 1 after the daemon stayed unreachable through every retry
        # -- re-running the whole reconcile is the recovery. At real session
        # end PartOf stops the unit, and a stop is not a restart trigger.
        Restart = "always";
        # 5 rather than 2, matching the daemon. Not every failure path pays the
        # retry loop's 10-13s: a config that loads but has no `bar` widget
        # answers active-windows fine and fails only at `eww open`, so sync
        # returns 1 at once and this interval alone sets the retry cadence. At 2s
        # that is five starts inside ten seconds -- exactly the default burst --
        # so what the unit did next would hinge on StartLimitIntervalSec rather
        # than on this. At 5s the burst stays out of reach and that override goes
        # back to being the backstop it is described as.
        RestartSec = 5;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Bar program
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
      "eww/bar.yuck".source = ../files/eww/bar.yuck;
      "eww/clock.yuck".source = ../files/eww/clock.yuck;
      "eww/controls.yuck".source = ../files/eww/controls.yuck;
      "eww/eww.yuck".source = ../files/eww/eww.yuck;
      "eww/hyprland.yuck".source = ../files/eww/hyprland.yuck;
      "eww/system.yuck".source = ../files/eww/system.yuck;
      "eww/scripts".source = ewwScripts;
      "eww/eww.scss".text = import ../files/eww/eww.scss.nix { inherit (config.theme) palette; };
    };

    # Lock screen program
    programs.hyprlock = {
      enable = true;

      # https://wiki.hyprland.org/Hypr-Ecosystem/hyprlock/
      settings = {
        general = {
          # hyprlock 0.9.x removed `general:grace`; the only way to set one is
          # the --grace CLI flag. The idle listener passes --grace 5 (see
          # hypridle below); manual Super+L and suspend run hyprlock without
          # the flag, and its CLI default is 0, so they ask for the password
          # immediately.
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
    xdg.configFile."swaylock/effect-blue-filter".source = ../files/swaylock/effect-blue-filter;

    # Swayidle
    services.hypridle =
      let
        # hyprctl dispatch evaluates its argument as Lua under a lua config, so
        # the old "dispatch dpms off" is a syntax error. hypridle runs these
        # values through sh, so the single quotes reach hyprctl intact.
        dpms = action: "${pkgs.hyprland}/bin/hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
      in
      {
        enable = true;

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
              # Launch hyprlock directly (not via loginctl) so we can pass --grace,
              # giving 5s after the lock appears where any input dismisses it
              # without a password. Manual lock + suspend still go through
              # loginctl/lock_cmd, which runs hyprlock with no flag -- the CLI
              # default is grace 0 -- so they require the password immediately.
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
