# Home Manager configuration modules

This repository provides reusable
[Home Manager](https://github.com/nix-community/home-manager) modules for a
NixOS system, a `lib.mkHome` builder for consumer flakes, and a standalone
`homeConfigurations.default` for testing the shared modules.

## Requirements

- NixOS with flakes enabled
- The `home-manager` CLI

## Quick usage

Build the standalone default configuration from the repository root:

```sh
home-manager build --flake .#default
```

The standalone output sets generic placeholder values for the required
`home.username`, `home.homeDirectory`, and `home.stateVersion` options. Builds
go into `./result`; per-variant outputs are under
`./result/specialisation/{specialization}/`. Run `nix flake update` from the
repository root to update pinned inputs. Machine-specific configurations live in
a separate flake that imports this repository and calls `lib.mkHome` with its
own modules, which must set those three options.

## Documentation

[`AGENTS.md`](/AGENTS.md) documents the repository context, commands, and
conventions. [`docs/AGENTS.md`](/docs/AGENTS.md) documents the layout rules for
longer docs.
