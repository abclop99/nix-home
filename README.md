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
`home.username`, `home.homeDirectory`, `home.stateVersion`,
`modules.flake.path`, and `modules.flake.output` options. Builds go into
`./result`; the `dark` and `light` specialisations are under
`./result/specialisation/`. Run `nix flake update` from the repository root to
update pinned inputs.

## Consumer flakes

Machine-specific configurations live in a separate flake that consumes this
repository as the `homeModules` input and calls `lib.mkHome` with its own host
module. Real machine values and other non-secret private configuration belong in
the consumer repository.

A minimal consumer flake:

```nix
{
  inputs.homeModules.url = "git+file:///path/to/public?ref=refs/heads/main";

  outputs =
    { homeModules, ... }:
    {
      homeConfigurations.default = homeModules.lib.mkHome {
        modules = [ ./default.nix ];
      };
    };
}
```

`lib.mkHome` supplies this repository's pinned inputs, nixpkgs configuration,
overlays, and Catppuccin module, so the consumer only needs the `homeModules`
input. Consumers that need their own `nixpkgs` or `home-manager` versions can
declare those inputs and override the public flake's inputs via `follows`. The
host module must set the required options listed under
[Quick usage](#quick-usage).

For a local Git checkout, include an explicit ref such as `?ref=refs/heads/main`
in the input URL. Without one, Nix resolves the currently checked-out branch, so
`nix flake update` follows whichever branch is checked out locally.

## Documentation

[`AGENTS.md`](/AGENTS.md) documents the repository context, commands, and
conventions. [`docs/AGENTS.md`](/docs/AGENTS.md) documents the layout rules for
longer docs.
