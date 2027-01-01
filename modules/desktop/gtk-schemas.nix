# GSettings schemas for unwrapped desktop applications launched from the
# session. Wrapped applications already carry their own copies through
# XDG_DATA_DIRS; GSETTINGS_SCHEMA_DIR is additive.
#
# gsettings-desktop-schemas supplies org.gnome.desktop.interface, which GTK
# reads for text-scaling-factor when deriving xft-dpi. Without it GTK leaves
# xft-dpi at -1; Firefox computes pt * dpi / 72, yielding a negative font size
# and vanishing chrome labels. gtk3 supplies org.gtk.Settings.FileChooser,
# whose absence aborts GTK3's in-process file chooser.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # nixpkgs installs schemas under share/gsettings-schemas/<name>/, one level
  # deeper than the share/glib-2.0/schemas path GLib scans by default.
  schemaDir = p: "${p}/share/gsettings-schemas/${p.name}/glib-2.0/schemas";
  schemaDirs = lib.concatMapStringsSep ":" schemaDir [
    pkgs.gsettings-desktop-schemas
    pkgs.gtk3
  ];
in
{
  options.modules.gtkSchemas.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Set the session's `GSETTINGS_SCHEMA_DIR` to the schema directories from
      `gsettings-desktop-schemas` and `gtk3`. A consumer-defined value replaces
      this default.
    '';
  };

  config = lib.mkIf config.modules.gtkSchemas.enable {
    # mkDefault lets consumers supply their own schema path without mkForce.
    home.sessionVariables.GSETTINGS_SCHEMA_DIR = lib.mkDefault schemaDirs;
  };
}
