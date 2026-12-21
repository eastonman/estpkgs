<div align="center">
  <br />
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="assets/logo-light.svg" />
    <img alt="estpkgs" src="assets/logo-light.svg" width="330" />
  </picture>

  <p>
    <strong>Packages-only Nix flake</strong> for software not carried in <a href="https://github.com/NixOS/nixpkgs">nixpkgs</a>.<br />
    <sub>No NixOS or Home Manager modules — host configuration stays with the consumer.</sub>
  </p>

  <p>
    <a href="https://github.com/eastonman/estpkgs/actions/workflows/ci.yaml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/eastonman/estpkgs/ci.yaml?branch=main&style=flat-square&label=CI&labelColor=1e293b" /></a>
    <a href="https://github.com/eastonman/estpkgs/actions/workflows/bumpkin.yaml"><img alt="bumpkin" src="https://img.shields.io/github/actions/workflow/status/eastonman/estpkgs/bumpkin.yaml?branch=main&style=flat-square&label=bumpkin&labelColor=1e293b" /></a>
    <a href="flake.nix"><img alt="nixpkgs 26.11" src="https://img.shields.io/badge/nixpkgs-26.11-5277C3?style=flat-square&logo=nixos&logoColor=white&labelColor=1e293b" /></a>
    <img alt="Platforms" src="https://img.shields.io/badge/platforms-x86__64--linux%20%7C%20aarch64--linux%20%7C%20aarch64--darwin-4A70BF?style=flat-square&labelColor=1e293b" />
    <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-7EBAE4?style=flat-square&labelColor=1e293b" /></a>
  </p>

  <p>
    <a href="#packages">Packages</a> &nbsp;&middot;&nbsp;
    <a href="#usage">Usage</a> &nbsp;&middot;&nbsp;
    <a href="#repository">Repository</a> &nbsp;&middot;&nbsp;
    <a href="#license--attribution">License</a>
  </p>
</div>

---

## Packages

| Package | Platforms | Description |
| --- | --- | --- |
| [`geopulse`](pkgs/ge/geopulse/README.md) | `x86_64-linux` `aarch64-linux` | Self-hosted location history and timeline platform (prebuilt native backend + web UI). **Unfree:** BSL 1.1, personal use. |
| [`rybbit`](pkgs/ry/rybbit/README.md) | `x86_64-linux` `aarch64-linux` | Self-hosted web analytics built from source with a minimal UI unlock patch. |
| [`sljit`](pkgs/sl/sljit.nix) | `x86_64-linux` `aarch64-linux` `aarch64-darwin` | Platform-independent low-level Stack-Less JIT compiler static library (`libsljit.a`). |
| [`telegram-macos`](pkgs/te/telegram-macos.nix) | `aarch64-darwin` | Native Swift Telegram client (`Telegram Swift.app`), preserving upstream's code signature. |

> `packages.<system>` filters by `meta.platforms`; `overlays.default` is unfiltered (`final: prev:`). Overlay consumers must allow `geopulse` through `nixpkgs.config.allowUnfreePredicate`.

## Usage

### Flake input

```nix
{
  inputs.estpkgs = {
    url = "github:eastonman/estpkgs";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

### Overlay or direct package

```nix
# Overlay
nixpkgs.overlays = [ inputs.estpkgs.overlays.default ];

# Direct package
inputs.estpkgs.packages.${pkgs.stdenv.hostPlatform.system}.rybbit
```

### Build directly

```sh
nix build github:eastonman/estpkgs#rybbit          # Linux
nix build github:eastonman/estpkgs#sljit           # Linux / macOS
nix build github:eastonman/estpkgs#telegram-macos  # macOS
```

> [!NOTE]
> **Pin & caching:** Fixed-output hashes (such as rybbit's `pnpmDeps`) are verified against `nixos-26.11`, and there is no binary cache yet. With `inputs.nixpkgs.follows` on another branch, a fetcher change can produce a hash mismatch; override the hash or follow `nixos-26.11`.

## Repository

| Area | Details |
| --- | --- |
| **Layout** | `pkgs/<two letters>/<name>/package.nix` or `pkgs/<two letters>/<name>.nix` (auto-discovered, matching nixpkgs' `pkgs/by-name`). Format with `nix fmt`. |
| **CI** | [`.github/workflows/ci.yaml`](.github/workflows/ci.yaml) checks formatting, `statix`/`deadnix`, audits the workflow files themselves with [`zizmor`](https://docs.zizmor.sh/), evaluates the flake across all systems, and builds every package on `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin` (skipping builds on doc-only changes). Third-party actions are hash-pinned, and the Nix store is restored from the GitHub Actions cache. |
| **Automated updates** | [`.github/workflows/bumpkin.yaml`](.github/workflows/bumpkin.yaml) runs [74k1/bumpkin](https://github.com/74k1/bumpkin) daily on Linux and macOS with full builds before opening update PRs. [Dependabot](.github/dependabot.yml) keeps the hash-pinned workflow actions and `flake.lock` current, one grouped PR per ecosystem per week after a seven-day cooldown. |

## License & Attribution

Packaging and flake files are MIT ([`LICENSE`](LICENSE)). Patches against copyleft software carry the upstream project's license; see [`NOTICE`](NOTICE) and per-package `NOTICE` files for third-party terms.

`pkgs/ry/rybbit/package.nix` started from [74k1/tixpkgs](https://github.com/74k1/tixpkgs) (MIT); copyright stays with its authors.
