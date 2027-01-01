# Configurable randomised wallpapers, defaulting to Hyprland's contest set,
# via wpaperd.
#
# Three parts in order: a configurable fetched image set, an optional
# build-time downscale, and the wpaperd user service that cycles them.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.wallpaper;

  baseUrl = "https://hypr.land/imgs/blog/contestWinners";

  # The default set: every image published at
  # https://hypr.land/news/contestWinners/. Adding one is a name and a hash:
  #
  #   nix hash convert --hash-algo sha256 --to sri \
  #     (curl -sL <url> | sha256sum | cut -d' ' -f1)
  #
  # There is no fallback if hypr.land ever changes or removes these: a hash
  # mismatch fails the build outright.
  imageHashes = {
    Honkadaloonga = "sha256-Yu4IGwzA5VXTKjbNptWqUDAVNLlkZKUX8AhSdbC46no=";
    Kath = "sha256-l7sf7ZueG3H9joFK7Burcd31+8b/vWoJwtcLCIH4Ey4=";
    end_4 = "sha256-DF4VzvqWtZONt62BfinrlEfmsO7x79tzYA8vpROQA14=";
    alba4k = "sha256-DQPJLa/a4x1ArMAtYx6KfE3NG+Qy4U/lLmafF0h1ulA=";
    corndog = "sha256-MUgLZW4GgZLHLYUvOmeKmhI27MJeT6Il4dY345DKguU=";
    Meptl = "sha256-tKnFnlJm+H8albiF+m/5fSICSdLaY+W9WLHMeeBefmw=";
    Sollee = "sha256-UwnNXVRNvM5JADJlocfJF+zCdIMi6Jm4Ey4cuI/n7h0=";
    srev = "sha256-jNYEbbcA5tILeRXaABYxFdHiBRGeHhNqaVq4v8sGFrE=";
    VDawg = "sha256-XNy7RH7O5jWWEOq1f/a35PDKGfXbTGSm5bYvL1o6PY8=";
  };

  contestImages = lib.mapAttrs' (
    name: hash:
    lib.nameValuePair "${name}.png" {
      url = "${baseUrl}/${name}.png";
      inherit hash;
    }
  ) imageHashes;

  fetched = lib.mapAttrs (
    _: image:
    pkgs.fetchurl {
      inherit (image) url hash;
    }
  ) cfg.images;

  # One derivation per image rather than one for the whole set, so adding an
  # image builds only that image. `>` is ImageMagick's shrink-only geometry,
  # which lets images already within the limit pass through; it must stay
  # quoted or the shell takes it as a redirect.
  scale =
    name: src:
    pkgs.runCommand "wallpaper-${name}" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
      magick ${src} -resize '${cfg.maxSize}>' $out
    '';

  images = if cfg.maxSize == null then fetched else lib.mapAttrs scale fetched;

  wallpapers = pkgs.linkFarm "wallpaper-set" images;

  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
in
{
  options.modules.wallpaper = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable wallpaper configuration.";
    };
    images = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            url = lib.mkOption {
              type = lib.types.str;
              description = "Full URL to fetch the image from.";
            };
            hash = lib.mkOption {
              type = lib.types.str;
              description = "SRI hash of the image.";
            };
          };
        }
      );
      default = contestImages;
      description = ''
        Images to install under `Pictures/Wallpapers/contest`, keyed by
        filename (including extension). Defining this option replaces the
        default Hyprland contest set wholesale. Also lower
        `services.wpaperd.settings.default.queue-size` below the number of
        supplied images: the picker wraps when the set is no larger than the
        queue.
      '';
    };
    maxSize = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      example = "3840x2160";
      description = ''
        Optional shrink-only ImageMagick geometry for fetched images, e.g.
        `"3840x2160"`. The module appends `>` itself. `null` keeps the
        originals.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # A single symlinked subdirectory rather than one entry per image:
    # image-set changes never churn $HOME, and hand-placed files live in the
    # parent alongside `contest`, not beside the managed images. `recursive`
    # below follows the symlink.
    home.file."Pictures/Wallpapers/contest".source = wallpapers;

    services.wpaperd = {
      enable = lib.mkDefault true;

      # `default` is the base for every display, so no monitor is named
      # anywhere and an output that appears at runtime inherits this without
      # being reconciled -- the reason wpaperd was chosen over anything needing
      # a sync-bars equivalent.
      #
      # Multiword keys are kebab-case, under serde's deny_unknown_fields. The
      # man page shows them in snake_case and is wrong. Getting one wrong does
      # NOT fail the daemon: wpaperd logs the parse error, falls back to an
      # empty config, and runs on drawing nothing, so the unit stays `active
      # (running)` and `Restart=always` never fires. `wpaperctl get-all` is the
      # only thing that tells the two apart.
      #
      # These settings use lib.mkDefault so native services.wpaperd.settings
      # overrides work without mkForce.
      settings.default = {
        path = lib.mkDefault wallpaperDir;
        duration = lib.mkDefault "1h";
        sorting = lib.mkDefault "random";

        # Cover and crop, scaling by aspect ratio alone. `fit` would letterbox
        # images wider than 16:9.
        mode = lib.mkDefault "center";

        recursive = lib.mkDefault true;

        # Keep below the image count. image_picker.rs sets
        # `wrap = files.len() <= queue.len()`; with wrap on, the picker cycles
        # the buffered images instead of choosing new random ones once the
        # buffer fills. wpaperd's default queue size is 10, so it exceeds the
        # default nine-image set. Raise or lower this with the image count.
        "queue-size" = lib.mkDefault 4;
      };

      # `group` is deliberately unset: setting it would make every display show
      # the same image. Leaving it off is what gives each monitor its own
      # rotation.
    };
  };
}
