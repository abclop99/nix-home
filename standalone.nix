{ ... }:
{
  home.username = "user";
  home.homeDirectory = "/home/user";
  home.stateVersion = "23.11";

  modules.flake.path = "/home/user/.config/home-manager/private";
  modules.flake.output = "default";

  modules.cli.groups.media-tools.enable = true;

  modules.uutils-coreutils-noprefix.enable = true;
  modules.trashy.enable = true;
  modules.usbutils.enable = true;

  programs.ripgrep.enable = true;
  programs.zellij.enable = true;
  programs.bat.enable = true;

  services.darkman.settings = {
    usegeoclue = true;
  };
}
