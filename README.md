# estpkgs

A packages-only Nix flake for software not carried in [nixpkgs](https://github.com/NixOS/nixpkgs).
No NixOS or Home Manager modules are exported; host configuration stays with the consumer.

## Packages

| Package | Version | Platforms | Description |
| --- | --- | --- | --- |
| [`rybbit`](pkgs/ry/rybbit/README.md) | `2.10.0` | `x86_64-linux`, `aarch64-linux`* | Self-hosted web analytics built from source with a minimal UI unlock patch. |
| [`sljit`](pkgs/sl/sljit.nix) | `0-unstable-2026-11-07` | `x86_64-linux`, `aarch64-linux`*, `aarch64-darwin` | Platform-independent low-level Stack-Less JIT compiler static library (`libsljit.a`). |
| [`telegram-macos`](pkgs/te/telegram-macos.nix) | `13.5.0` | `aarch64-darwin` | Native Swift Telegram client (`Telegram Swift.app`), preserving upstream's code signature. |

\* `aarch64-linux` is exported but untested.

`packages.<system>` filters by `meta.platforms`. `overlays.default` is unfiltered (`final: prev:`).

## Usage

```nix
{
  inputs.estpkgs = {
    url = "github:eastonman/estpkgs";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

```nix
# Overlay
nixpkgs.overlays = [ inputs.estpkgs.overlays.default ];

# Direct package
inputs.estpkgs.packages.${pkgs.stdenv.hostPlatform.system}.rybbit
```

```sh
nix build github:eastonman/estpkgs#rybbit          # Linux
nix build github:eastonman/estpkgs#telegram-macos  # macOS
```

> **Pin & caching:** This flake pins `nixos-26.11` and has no binary cache yet. If you follow a different `nixpkgs` branch and hit a dependency hash mismatch, re-pin `estpkgs` or refresh the hash.

## Repository

- **Layout:** `pkgs/<two letters>/<name>/package.nix` or `pkgs/<two letters>/<name>.nix` (auto-discovered, matching nixpkgs' `pkgs/by-name`). Format with `nix fmt`.
- **CI:** [`.github/workflows/ci.yaml`](.github/workflows/ci.yaml) checks formatting, `statix`/`deadnix`, flake evaluation across all systems, and full package builds on `x86_64-linux` and `aarch64-darwin` (skipping builds on doc-only changes).
- **Automated updates:** [`.github/workflows/bumpkin.yaml`](.github/workflows/bumpkin.yaml) runs [74k1/bumpkin](https://github.com/74k1/bumpkin) daily on Linux and macOS with full builds before opening update PRs.

## License & attribution

Packaging and flake files are MIT ([`LICENSE`](LICENSE)). Patches against copyleft software carry the upstream project's license; see [`NOTICE`](NOTICE) and per-package `NOTICE` files for third-party terms.

`pkgs/ry/rybbit/package.nix` started from [74k1/tixpkgs](https://github.com/74k1/tixpkgs) (MIT); copyright stays with its authors.
