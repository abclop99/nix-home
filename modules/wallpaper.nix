# Randomised wallpapers from Hyprland's wallpaper contest, via wpaperd.
#
# Three parts in order: a pinned image set fetched from hypr.land, a build-time
# downscale, and the wpaperd user service that cycles them.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = import ../nixpkgs-config.nix;
  };

  baseUrl = "https://hypr.land/imgs/blog/contestWinners";

  # The three winners and six honorable mentions from
  # https://hypr.land/news/contestWinners/ -- every image that page publishes.
  # Adding one is a name and a hash:
  #
  #   nix hash convert --hash-algo sha256 --to sri (curl -s <url> | cut -d' ' -f1)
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

  # The three winners are 7680x4320, twice the largest panel here in each
  # direction. wpaperd holds two full-resolution RGBA textures per output for
  # its fade, so an 8K image costs 133 MB per texture against 33 MB at 4K -- on
  # a host that composites the external monitor on the Intel iGPU and blits the
  # result to the Quadro. `mode = "center"` scales by aspect ratio alone, so
  # this changes nothing about how any of them is composed.
  #
  # Set false to keep the originals; everything below follows from the flag.
  downscale = true;
  maxSize = "3840x2160";

  fetched = lib.mapAttrs (
    name: hash:
    pkgs.fetchurl {
      url = "${baseUrl}/${name}.png";
      inherit hash;
    }
  ) imageHashes;

  # One derivation per image rather than one for the whole set, so adding a
  # tenth wallpaper rebuilds one thing. `>` is ImageMagick's shrink-only
  # geometry, which is what lets the four images already at or below 4K pass
  # through untouched -- it must stay quoted or the shell takes it as a
  # redirect.
  scale =
    name: src:
    pkgs.runCommand "wallpaper-${name}.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
      magick ${src} -resize '${maxSize}>' $out
    '';

  images = if downscale then lib.mapAttrs scale fetched else fetched;

  wallpapers = pkgs.linkFarm "hyprland-contest-wallpapers" (
    lib.mapAttrs' (name: src: lib.nameValuePair "${name}.png" src) images
  );

  wallpaperDir = "${config.home.homeDirectory}/Pictures/Wallpapers";
in
{
  options.modules.wallpaper.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable wallpaper configuration.";
  };

  config = lib.mkIf config.modules.wallpaper.enable {
    # A single symlinked subdirectory rather than nine separate entries: an
    # image-set change then never churns $HOME, and files dropped in by hand
    # live in the parent, where they cannot collide with a declared name (a
    # collision would abort activation with "would be clobbered"). Reaching
    # into it is what `recursive` below is for.
    #
    # ~/Pictures itself is guaranteed by xdg.userDirs.createDirectories.
    home.file."Pictures/Wallpapers/contest".source = wallpapers;

    services.wpaperd = {
      enable = true;

      # 1.3.0, from unstable; nixpkgs 26.05 pins 1.2.2. The gap between them is
      # not cosmetic -- it covers every subsystem this module uses: "Correctly
      # handle multiple monitors", "(transitions) They work now",
      # "(image_picker) Remove legacy code, fixing random sorting",
      # "(image_picker) Fix queue handling when there are few images",
      # "(nvidia) Resolve EGL driver bugs" and "(config) Respect default
      # recursive value". Same shape as claude-code in modules/packages.nix.
      package = pkgs-unstable.wpaperd;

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
      settings.default = {
        path = wallpaperDir;
        duration = "1h";
        sorting = "random";

        # Cover and crop, scaling by aspect ratio alone. `fit` would letterbox
        # the two images wider than 16:9 (Kath 7680x4191, srev 6400x3375).
        mode = "center";

        recursive = true;

        # Must stay below the image count. image_picker.rs sets
        # `wrap = files.len() <= queue.len()`, and with wrap on, Queue::next
        # never returns None -- which is the signal that means "draw a new
        # random". So the default of 10 against nine images silently stops
        # randomising once the history fills and cycles a fixed ring instead.
        # Raise it only in step with the image set.
        "queue-size" = 4;
      };

      # `group` is deliberately unset: setting it would make every display show
      # the same image. Leaving it off is what gives each monitor its own
      # rotation.
    };
  };
}
