# Machine-local coordinates consumed by modules/theme.nix. Tracked in git with
# placeholder content; the real values live only on disk via
# `git update-index --skip-worktree` (see private/README.md).
#
# Both null means use geoclue. If both are set, darkman uses them instead and
# geoclue is disabled. If only one is set, geoclue is used.
{
  latitude = null;
  longitude = null;
}
