{ config, lib, ... }:
{
  config = lib.mkIf config.programs.keepassxc.enable {
    programs.keepassxc.autostart = lib.mkDefault true;
    xdg.autostart.enable = lib.mkDefault true;
  };
}
