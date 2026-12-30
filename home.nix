{
  config,
  pkgs,
  inputs,
  lib,
  ...
}:
{
  imports = [
    ./modules/fonts.nix
    ./modules/cli/groups.nix
    ./modules/cli/shell.nix
    ./modules/cli/editor.nix
    ./modules/cli/terminal.nix
    ./modules/cli/bat.nix
    ./modules/cli/tools.nix
    ./modules/cli/media-tools.nix
    ./modules/cli/zellij.nix
    ./modules/git.nix
    ./modules/services.nix
    ./modules/flake.nix
    ./modules/desktop/apps.nix
    ./modules/desktop/gaming.nix
    ./modules/desktop/groups.nix
    ./modules/desktop/hyprland.nix
    ./modules/desktop/keepassxc.nix
    ./modules/desktop/launcher.nix
    ./modules/desktop/rustdesk.nix
    ./modules/desktop/syncthingtray.nix
    ./modules/desktop/firefox.nix
    ./modules/desktop/librewolf.nix
    ./modules/desktop/vscode.nix
    ./modules/theme.nix
    ./modules/desktop/wallpaper.nix
    ./modules/ai.nix
  ];

  config = {
    nix = {
      package = pkgs.nix;
      settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      # GitHub token for `nix flake update` (API rate limit).
      #   - Setup:
      #     - Create a classic PAT with no scopes.
      #     - Write `access-tokens = github.com=<PAT>` to
      #       `~/.config/nix/github-access-tokens.conf` (mode 0600),
      #       avoiding shell history (e.g. `read -s` in fish).
      #   - When editing the include below:
      #     - Keep the path relative: Nix resolves it from the directory of
      #       `~/.config/nix/nix.conf`, not the `/nix/store` symlink target.
      #     - Keep the `!` in `!include`: a missing token file must not fail
      #       the Home Manager build or Nix runtime.
      #     - Keep the token out of `nix.settings`, `home.file`, and
      #       `xdg.configFile`: those copy it into the world-readable Nix store.
      extraOptions = ''
        !include github-access-tokens.conf
      '';
    };

    xdg = {
      enable = lib.mkDefault true;
      userDirs = {
        enable = lib.mkDefault true;
        createDirectories = lib.mkDefault true;
        # Set explicitly so XDG_*_DIR variables are exported regardless of the
        # stateVersion-dependent default.
        setSessionVariables = lib.mkDefault true;
      };
    };

    home.sessionVariables = {
      EDITOR = "hx";
    };

    programs.gpg.enable = lib.mkDefault true;
    home.packages = lib.mkIf config.programs.gpg.enable [ pkgs.pinentry-all ];

    programs.ssh = {
      enable = lib.mkDefault true;
      enableDefaultConfig = false;

      # `ForwardAgent` and `ForwardX11` are deliberately absent from
      # `settings."*"`: a wildcard would enable them for every host, and HM
      # emits that block before `extraConfig`, so per-host entries supplied
      # through `programs.ssh.extraConfig` could not override them.
      #   - ForwardAgent lets any connected server use your loaded keys to
      #     authenticate elsewhere.
      #   - ForwardX11 exposes your display to the remote server.
      # Enable either per host in `programs.ssh.extraConfig`.
      settings."*" = {
        Compression = true;
        ControlMaster = "auto";
      };
    };

    nixpkgs.config = import ./nixpkgs-config.nix;

    programs.home-manager = {
      enable = lib.mkDefault true;
      # Set HOME_MANAGER_PATH in the CLI wrapper so `<home-manager/...>`
      # lookups resolve to the flake input rather than the ambient NIX_PATH.
      # The package is read-only and built from this config's `pkgs`, so it
      # already uses the same nixpkgs revision.
      path = "${inputs.home-manager}";
    };
  };
}
