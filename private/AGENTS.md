# Private configuration

This directory holds machine-local configuration for this repository. The
configuration files here must not enter the public repository.

The authoritative list of protected files is `SKIP_WORKTREE_FILES` in
`../hooks/pre-commit`. Each listed file is tracked with placeholder content;
on a configured clone it is marked `--skip-worktree`, so its real values live
only in the working tree.

## Per-clone setup

Run from the repository root:

1. Activate the pre-commit guard, which rejects staged changes to the listed
   files, with `git config core.hooksPath hooks`.
2. Apply `git update-index --skip-worktree` to each file in
   `SKIP_WORKTREE_FILES`.
3. Populate the real values in the working tree.

## Changing placeholders

- To change a placeholder's structure, edit it, stage it, and commit with
  `--no-verify`; then restore the real content and re-apply `--skip-worktree`
  if needed.
- To add a private file, add it to `SKIP_WORKTREE_FILES` and mark it with
  `git update-index --skip-worktree`.

## Caveats

- Git operations such as `git reset --hard`, branch checkouts, and
  `git stash pop` can replace working-tree content with placeholders or clear
  the skip-worktree flag. Verify the files after such operations.
- Editing a skip-worktree file alone does not invalidate Nix's flake cache. The
  `git+file:` fetcher includes such files from the working tree, but keys its
  cache by HEAD revision and git-visible changes.
- The cache is invalidated by a real change to a git-visible tracked file (for
  example `flake.lock`), a new commit, or deleting the cache row.
- The cache is not invalidated by `--refresh`, touching the file, or
  `--option eval-cache false`.
- Old snapshots remain cached under their keys. Returning the git-visible dirty
  state to an earlier combination can replay that snapshot's private values.
- To confirm which snapshot Nix fetched, compare a working-tree file with the
  same path under the store path reported by `nix flake metadata`.
