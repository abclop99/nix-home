# Home Manager configuration

This repository is a
[Home Manager](https://github.com/nix-community/home-manager) configuration for
a NixOS system. It defines the `abclop99` home configuration for `x86_64-linux`,
managing packages, dotfiles, and user services declaratively.

## Requirements

- NixOS with flakes enabled
- The `home-manager` CLI
- Fish for the `hm-build` and `hm-switch` abbreviations

## Setup

1. Clone this repository to `~/.config/home-manager`; the Fish abbreviations
   assume that path.
2. Enable the Git hooks with `git config core.hooksPath hooks` (the
   commit-message hook uses `gitmoji` or `npx`); configure the machine-local
   placeholders under `private/` as described in
   [`private/AGENTS.md`](/private/AGENTS.md).
3. Optionally set up the GitHub token used by `nix flake update`; see the
   `nix.extraOptions` comment in [`home.nix`](/home.nix).

## Quick usage

In Fish, use the abbreviations `hm-build` and `hm-switch`; `hm-switch` selects
the current specialisation via `darkman get`. From the repository root, run
`nix flake update` to update pinned flake inputs.

## Documentation

[`AGENTS.md`](/AGENTS.md) documents the repository layout, underlying
`home-manager` commands, specialisation handling, build outputs, and
conventions. [`docs/AGENTS.md`](/docs/AGENTS.md) documents the layout rules for
longer docs.
