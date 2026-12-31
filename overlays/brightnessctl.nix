# Build pkgs.brightnessctl from the pinned upstream snapshot (`brightnessctl`
# flake input) so hypridle and the eww script share one derivation.
{ src }:
final: prev:
{
  brightnessctl = prev.brightnessctl.overrideAttrs (old: {
    version = "git";
    inherit src;
    postPatch = ''
      substituteInPlace configure \
        --replace-fail "pkg-config" "$PKG_CONFIG"

      substituteInPlace 90-brightnessctl.rules \
        --replace-fail /bin/ ${final.coreutils}/bin/
    '';
    configurePhase = "./configure --enable-logind";
  });
}
