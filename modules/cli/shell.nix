{ config, lib, pkgs, ... }:
let
  # The consumer flake owns the home configuration and consumes this flake as
  # its reusable input.
  hmFlake = "${config.modules.flake.path}#${config.modules.flake.output}";
  hmSwitchSpecialisation = lib.optionalString (
    config.modules.theme.enable && config.services.darkman.enable
  ) " --specialisation (darkman get)";
in
{
  options.modules.shell.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable shared shell configuration.";
  };

  config = lib.mkIf config.modules.shell.enable {
    home.packages = [ pkgs.eza ];

    # nix-index adds the package and shell hooks; the file database still has to
    # be generated with `nix-index` or supplied by a nix-index-database source.
    programs.nix-index = {
      enable = lib.mkDefault true;
      enableFishIntegration = lib.mkDefault true;
      enableBashIntegration = lib.mkDefault true;
    };

    # Fish uses its built-in ANSI defaults: truecolour themes are read once at
    # shell startup, so a shell open across a theme switch goes stale, while
    # ANSI output recolours at draw time. Its syntax elements clear AA.
    programs.fish = {
      enable = lib.mkDefault true;
      shellAliases = {
        eza = "eza --icons=auto --color-scale=all --group --smart-group --header";
      };
      shellAbbrs =
        {
          ls = "eza";
          ll = "eza -l";
          la = "eza -a";
          laa = "eza -aa";
          lla = "eza -laa";
          llaa = "eza -laa";

          tree = "eza --tree";

          icat = "kitten icat";

          hm-switch = "home-manager switch --flake ${hmFlake}${hmSwitchSpecialisation}";
          hm-build = "home-manager build --flake ${hmFlake}";
        }
        // lib.optionalAttrs config.modules.cli.groups.media-tools.enable {
          youtube-download = "yt-dlp -x -f 'bestaudio[ext=m4a]' --add-metadata --embed-thumbnail --sponsorblock-remove music_offtopic";
        };
    };

    # Hand-written completions for tools that ship none. These serve both the
    # terminal and the launcher, since the launcher asks this same fish for its
    # answers -- which is most of the reason fish was chosen as the completion
    # source. grimblast has a fixed, documented grammar and ships no completion
    # file, so without this both get a directory listing instead.
    xdg.configFile."fish/completions/grimblast.fish".source = ../../files/fish/completions/grimblast.fish;

    programs.bash = {
      enable = lib.mkDefault true;
      enableVteIntegration = lib.mkDefault true;
    };

    # Atuin's built-in default theme uses ANSI colours for most meanings, so it
    # follows the terminal palette; catppuccin.atuin would bake a fixed flavour
    # into hex. Its Important meaning is ANSI white (slot 15), which is
    # unreadable as selected-tab text on light palettes such as Catppuccin
    # Latte and plain light kitty. Derive the theme and use bright red (slot 9)
    # for Important; Annotation remains the default theme's fixed steelblue.
    programs.atuin = {
      enable = lib.mkDefault true;
      enableFishIntegration = lib.mkDefault true;
      settings.theme.name = lib.mkDefault "default-ansi";
      themes."default-ansi" = {
        theme = {
          name = "default-ansi";
          parent = "default";
        };
        colors.Important = "@ansi_(9)";
      };
    };

    programs.fzf = {
      enable = lib.mkDefault true;
      historyWidget.command = ""; # Atuin already uses Ctrl+R
      enableFishIntegration = lib.mkDefault true;
      enableBashIntegration = lib.mkDefault true;
      # base16 restricts fzf to the terminal's sixteen palette slots. It is not
      # only about contrast: catppuccin.fzf puts hex into FZF_DEFAULT_OPTS,
      # which is exported at shell login, so a shell open across a darkman
      # switch runs even a brand-new fzf with the previous flavour's colours.
      # Being an environment variable makes it the most stubborn case of that
      # in this config -- worse than a config file, which at least gets re-read.
      defaultOptions = [ "--color=base16" ];
    };

    programs.zoxide = {
      enable = lib.mkDefault true;
      enableFishIntegration = lib.mkDefault true;
      enableBashIntegration = lib.mkDefault true;
      options = [
        "--cmd cd"
      ];
    };

    programs.direnv = {
      enable = lib.mkDefault true;
      nix-direnv.enable = lib.mkDefault true;
      # Keep each project's cache (nix-direnv's env and GC roots) under one
      # directory instead of a .direnv/ in the project. Delete a folder there
      # to let that project's devshell be collected.
      stdlib = ''
        declare -A direnv_layout_dirs
        direnv_layout_dir() {
          echo "''${direnv_layout_dirs[$PWD]:=$(
            hash="$(sha1sum - <<< "$PWD" | head -c40)"
            echo "''${XDG_CACHE_HOME:-$HOME/.cache}/direnv/layouts/$hash''${PWD//[^a-zA-Z0-9]/-}"
          )}"
        }
      '';
    };

    programs.starship = import ./starship.nix { inherit lib; };

    programs.pay-respects = {
      enable = lib.mkDefault true;
      enableFishIntegration = lib.mkDefault true;
      enableBashIntegration = lib.mkDefault true;
    };
  };
}
