{ config, lib, pkgs, ... }:
{
  options.modules.services.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable shared service configuration.";
  };

  config = lib.mkIf config.modules.services.enable {
    services.gnome-keyring = {
      enable = lib.mkDefault true;
    };

    services.syncthing = {
      enable = lib.mkDefault true;
      tray.enable = lib.mkDefault true;
    };

    services.mpd = {
      enable = lib.mkDefault true;
    };

    home.packages = lib.mkIf config.services.mpd.enable [ pkgs.mpc ];

    services.udiskie.enable = lib.mkDefault true;

    services.home-manager.autoUpgrade = {
      # Disabled: this switches unattended over whatever network exists, but
      # large substitutions here stall without the VPN (cloudflare-warp fails
      # at boot). Worse, the script is `set -euo pipefail`, so a run that dies
      # after `nix flake update` leaves flake.lock advanced with nothing
      # switched — which breaks the next manual hm-switch too. Re-enable once
      # the nix *daemon* has a working proxy (system-level, /persist/etc/nixos).
      enable = lib.mkDefault false;
      useFlake = lib.mkDefault true;
      flakeDir = lib.mkDefault config.modules.flake.path;
      frequency = lib.mkDefault "weekly";
      # HM 26.05 changed this default to [ ]; pin the pre-26.05 value so the
      # weekly auto-upgrade still runs nix flake update before switching.
      preSwitchCommands = lib.mkDefault [ "nix flake update" ];
    };

    services.home-manager.autoExpire.enable = lib.mkDefault true;

    nix.gc = {
      automatic = lib.mkDefault true;
      dates = lib.mkDefault "monthly";
      options = lib.mkDefault "--delete-older-than 30d";
    };
  };
}
