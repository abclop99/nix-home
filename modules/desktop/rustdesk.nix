{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.modules.rustdesk;

  # RustDesk stores server + auth options in RustDesk2.toml. api-server is
  # omitted: the OSS server doesn't need it, and a literal empty '' would
  # collide with Nix's '' string-escape inside this multiline string.
  rustdesk2Toml = pkgs.writeText "RustDesk2.toml" ''
    [options]
    custom-rendezvous-server = '${cfg.rendezvousServer}'
    relay-server = '${cfg.relayServer}'
    key = '${cfg.key}'
    verification-method = 'use-permanent-password'
    approve-mode = 'password'
  '';
in
{
  options.modules.rustdesk = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable RustDesk configuration. The package, config, and service are
        applied only when `rendezvousServer` is non-empty.
      '';
    };
    rendezvousServer = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Hostname of the self-hosted RustDesk rendezvous server.";
    };
    relayServer = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Hostname of the self-hosted RustDesk relay server.";
    };
    key = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Base64 contents of the self-hosted server's `id_ed25519.pub`.";
    };
  };

  # Stay completely inert unless enabled and a rendezvous server is configured:
  # a blank custom-rendezvous-server would make RustDesk silently fall back to
  # its PUBLIC servers. The package, config, and service are all gated here.
  config = lib.mkIf (cfg.enable && cfg.rendezvousServer != "") {
    home.packages = [ pkgs.rustdesk-flutter ];

    # Point the client at the self-hosted server and enable unattended (password)
    # access. RustDesk rewrites RustDesk2.toml at runtime, so it must be a MUTABLE
    # copy -- a read-only /nix/store symlink breaks RustDesk's writes. Install
    # it once, only if absent, so runtime edits (and the permanent password set
    # via `rustdesk --password`, which lives in the separate RustDesk.toml)
    # persist.
    home.activation.rustdeskConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      cfg="$HOME/.config/rustdesk/RustDesk2.toml"
      if [ ! -e "$cfg" ]; then
        $DRY_RUN_CMD mkdir -p "$HOME/.config/rustdesk"
        $DRY_RUN_CMD install -m600 ${rustdesk2Toml} "$cfg"
      fi
    '';

    # Pre-tick the screencast "Allow restore token" so unattended RustDesk
    # reconnects do not re-prompt the xdg-desktop-portal-hyprland picker.
    # This is xdg-desktop-portal-hyprland's own backend config (Hyprlang
    # format), not the portal Settings routing in modules/theme.nix. The
    # section is `screencopy`, not `screencast`. A token is only created when
    # RustDesk requests `persist_mode`.
    xdg.configFile."hypr/xdph.conf".text = ''
      screencopy {
          allow_token_by_default = true
      }
    '';

    # Run RustDesk headless in the graphical session so the machine stays
    # reachable unattended. `--server` has no window, so activation-driven
    # restarts cannot pop up a GUI that closing would leave stopped. It also
    # auto-spawns the `rustdesk --tray` icon (the GUI only spawns it when a
    # server process exists). It blocks in the foreground, so Type=simple tracks
    # it and the tray child shares its cgroup. Open the full GUI on demand with
    # `rustdesk` or the tray's "Open" item.
    systemd.user.services.rustdesk = {
      Unit = {
        Description = "RustDesk unattended server (headless)";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        ExecStart = "${pkgs.rustdesk-flutter}/bin/rustdesk --server";
        Slice = "session.slice";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
