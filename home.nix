{ pkgs, inputs, ... }:
{
  imports = [
    ./modules/packages.nix
    ./modules/shell.nix
    ./modules/editor.nix
    ./modules/terminal.nix
    ./modules/git.nix
    ./modules/services.nix
    ./modules/hyprland.nix
    ./modules/launcher.nix
    ./modules/rustdesk.nix
    ./modules/firefox.nix
    ./modules/librewolf.nix
    ./modules/vscode.nix
    ./modules/theme.nix
    ./modules/wallpaper.nix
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

    home.username = "abclop99";
    home.homeDirectory = "/home/abclop99";
    home.stateVersion = "23.11";

    xdg = {
      enable = true;
      userDirs = {
        enable = true;
        createDirectories = true;
        # Explicitly set true to choose the legacy default for
        # `home.stateVersion` 23.11, keeping XDG_*_DIR vars exported and
        # silencing Home Manager's stateVersion migration warning.
        setSessionVariables = true;
      };
    };

    home.sessionVariables = {
      EDITOR = "hx";
    };

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;

      # `ForwardAgent` and `ForwardX11` are deliberately absent from
      # `settings."*"`: a wildcard would enable them for every host, and HM
      # emits that block before `extraConfig`, so per-host entries in
      # private/ssh/config could not override them.
      #   - ForwardAgent lets any connected server use your loaded keys to
      #     authenticate elsewhere.
      #   - ForwardX11 exposes your display to the remote server.
      # Enable either per host in private/ssh/config.
      settings."*" = {
        Compression = true;
        ControlMaster = "auto";
      };

      extraConfig =
        if (builtins.pathExists ./private/ssh/config) then (builtins.readFile ./private/ssh/config) else "";
    };

    fonts.fontconfig.enable = true;
    xdg.configFile."fontconfig/fonts.conf".source = ./files/fontconfig/fonts.conf;

    nixpkgs.config = import ./nixpkgs-config.nix;

    programs.home-manager = {
      enable = true;
      # Set HOME_MANAGER_PATH in the CLI wrapper so `<home-manager/...>`
      # lookups resolve to the flake input rather than the ambient NIX_PATH.
      # The package is read-only and built from this config's `pkgs`, so it
      # already uses the same nixpkgs revision.
      path = "${inputs.home-manager}";
    };
  };
}
