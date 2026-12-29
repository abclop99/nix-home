{
  config,
  lib,
  pkgs,
  ...
}:

let
  fonts = with pkgs; [
    nerd-fonts.fira-code
    nerd-fonts.victor-mono
    nerd-fonts.symbols-only
    cm_unicode
    atkinson-hyperlegible
    libertinus
  ];

  cliTools = with pkgs; [
    uutils-coreutils-noprefix
    ripgrep
    semgrep
    eza
    mosh
    feh
    trashy
    usbutils
    wl-clipboard
    yt-dlp
    nix-index
    nil
    # On PATH for Claude Code's security-guidance plugin. Its sg-python.sh shim
    # probes python3.13/3.12/3.11/3.10, then python3/python/py -3, and offers no
    # way to be pointed at an interpreter, so it needs one under a bare name.
    # Its claude_agent_sdk venv under ~/.claude/security is built against
    # whichever it found; without a match the hook exits 1 and the plugin stops
    # doing anything, non-blocking and near-silent.
    #
    # Nothing in this repo needs it. eww's scripts carry their own interpreter
    # in their shebangs (ewwScripts, modules/desktop/hyprland.nix), so they keep
    # working without this package.
    python3
  ];

  apps = with pkgs; [
    pavucontrol
    keepassxc
    mesa-demos
    prismlauncher
    # Minecraft launcher; bundles jdk8/17/21/25.
    # In Java settings use "Detect" (not "Install recommended"); re-Detect if
    # the bundled JDK store path changes after garbage collection.
    modrinth-app
    calibre
    mpc
    qmk
    qmk-udev-rules
    micromamba
  ];

  gaming = with pkgs; [
    antimicrox
  ];

  mediaTools = with pkgs; [
    git-annex
    atomicparsley
    exiftool
    vorbis-tools
  ];
in
{
  options.modules.packages.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable shared package configuration.";
  };

  config = lib.mkIf config.modules.packages.enable {
    home.packages = fonts ++ cliTools ++ apps ++ gaming ++ mediaTools;

    # HM-managed so Catppuccin can theme them (see catppuccin.* in modules/theme.nix).
    programs.zellij = {
      enable = true;
      # Keybinds preserved verbatim from the pre-HM config — the repeated `bind`
      # nodes can't be expressed as a settings attrset, so they go through
      # extraConfig. Catppuccin theming is injected via catppuccin.zellij
      # (programs.zellij.settings) in modules/theme.nix.
      extraConfig = builtins.readFile ../files/zellij/keybinds.kdl;
    };
    programs.zathura.enable = true;
    programs.mpv.enable = true;
    # Without this there is no bat config file to write the theme into, and
    # bat silently renders in Monokai Extended under *both* variants. The
    # theme it now carries is base16 (modules/theme.nix), not a Catppuccin
    # one -- see the ANSI note there for why.
    programs.bat.enable = true;
  };
}
