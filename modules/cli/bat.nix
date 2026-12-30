{ config, lib, ... }:
{
  config = lib.mkIf config.programs.bat.enable {
    # base16 keeps bat on the terminal's sixteen palette slots: scrollback
    # recolours on a palette change and the output follows the terminal over
    # SSH. Truecolour themes bake fixed hex into cells; base16-256 reaches into
    # the fixed 6x6x6 cube instead.
    #
    # The cost is fewer distinct hues than a truecolour theme. The ANSI grey
    # slot overrides in modules/theme.nix keep the slots bat uses for
    # punctuation and line numbers visible on both flavours.
    programs.bat.config.theme = lib.mkDefault "base16";
  };
}
