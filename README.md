<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg" />
    <img alt="estpkgs" src="assets/logo-light.svg" width="280" />
  </picture>

  <p>
    <strong>Packages-only Nix flake</strong> for software I use that is not carried in <a href="https://github.com/NixOS/nixpkgs">nixpkgs</a>.<br />
    <sub>A personal flake: I will do my best to keep the packages maintained, with no guarantees.</sub>
  </p>

  <p>
    <a href="https://github.com/eastonman/estpkgs/actions/workflows/ci.yaml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/eastonman/estpkgs/ci.yaml?branch=main&style=flat-square&label=CI&labelColor=1e293b" /></a>
    <a href="https://github.com/eastonman/estpkgs/actions/workflows/bumpkin.yaml"><img alt="bumpkin" src="https://img.shields.io/github/actions/workflow/status/eastonman/estpkgs/bumpkin.yaml?branch=main&style=flat-square&label=bumpkin&labelColor=1e293b" /></a>
    <a href="flake.nix"><img alt="nixpkgs 26.11" src="https://img.shields.io/badge/nixpkgs-26.11-4A70BF?style=flat-square&logo=nixos&logoColor=white&labelColor=1e293b" /></a>
    <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-4A70BF?style=flat-square&labelColor=1e293b" /></a>
  </p>

  <p>
    <a href="#packages">Packages</a> &nbsp;&middot;&nbsp;
    <a href="#usage">Usage</a> &nbsp;&middot;&nbsp;
    <a href="#maintenance">Maintenance</a> &nbsp;&middot;&nbsp;
    <a href="#license">License</a>
  </p>
</div>

## Packages

| Package | Platforms | Description |
| --- | --- | --- |
| [`geopulse`](pkgs/ge/geopulse/README.md) | `x86_64-linux` `aarch64-linux` | Self-hosted location history and timeline platform (prebuilt native backend + web UI). **Unfree:** BSL 1.1, personal use. |
| [`gerber2ems`](pkgs/ge/gerber2ems/README.md) | `x86_64-linux` `aarch64-linux` `aarch64-darwin` | PCB signal-integrity EM simulator from Gerber files using `openEMS`, with a `gerbonara`/`resvg-py` `gerbv` shim. **Unfree dep:** `triangle` (non-commercial). |
| [`kipi`](pkgs/ki/kipi/README.md) | `x86_64-linux` `aarch64-linux` `aarch64-darwin` | DC/AC power-integrity and electro-thermal co-simulation tool for KiCad. **Unfree dep:** `triangle` (non-commercial). |
| [`openems`](pkgs/op/openems/README.md) | `x86_64-linux` `aarch64-linux` `aarch64-darwin` | Headless openEMS v0.37.0 FDTD solver (`openEMS`, `nf2ff`, and Python `CSXCAD`/`openEMS` bindings via `passthru.python`); overrides nixpkgs' older Linux-only `openems`. |
| [`rybbit`](pkgs/ry/rybbit/README.md) | `x86_64-linux` `aarch64-linux` | Self-hosted web analytics built from source with a minimal UI unlock patch. |
| [`sljit`](pkgs/sl/sljit.nix) | `x86_64-linux` `aarch64-linux` `aarch64-darwin` | Platform-independent low-level Stack-Less JIT compiler static library (`libsljit.a`). |
| [`telegram-macos`](pkgs/te/telegram-macos.nix) | `aarch64-darwin` | Native Swift Telegram client (`Telegram Swift.app`), preserving upstream's code signature. |

> `packages.<system>` filters by `meta.platforms`; `overlays.default` is unfiltered (`final: prev:`). Overlay consumers must allow `geopulse` and `triangle` (used by `gerber2ems` and `kipi`) through `nixpkgs.config.allowUnfreePredicate`.

## Usage

### Flake input

```nix
{
  inputs.estpkgs = {
    url = "github:eastonman/estpkgs";
    # Only if your nixpkgs input tracks nixos-26.11; see the note below.
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

> [!NOTE]
> **Pin:** fixed-output hashes (such as rybbit's `pnpmDeps`) are verified against `nixos-26.11`. Following a different nixpkgs branch can change a fetcher and produce a hash mismatch; in that case drop `follows` to use the tested pin, or override the hash.

### Overlay or direct package

```nix
# Overlay
nixpkgs.overlays = [ inputs.estpkgs.overlays.default ];

# Direct package
inputs.estpkgs.packages.${pkgs.stdenv.hostPlatform.system}.rybbit
```

### Build directly

```sh
nix build github:eastonman/estpkgs#geopulse        # Linux
nix build github:eastonman/estpkgs#gerber2ems      # Linux / macOS
nix build github:eastonman/estpkgs#kipi            # Linux / macOS
nix build github:eastonman/estpkgs#openems         # Linux / macOS (Python env: #openems.python)
nix build github:eastonman/estpkgs#rybbit          # Linux; deployments need .override { backendUrl = "…"; }
nix build github:eastonman/estpkgs#sljit           # Linux / macOS
nix build github:eastonman/estpkgs#telegram-macos  # macOS
```

The package READMEs linked in the table list deployment requirements; rybbit in particular bakes its public origin in at build time.

## Maintenance

This repo uses AI agents for maintenance and will continue to do so. Almost all packages in this repo are ones I use myself; feel free to use them if they fit your needs. I am not familiar with the nixpkgs contribution workflow, so if you think any of these packages belong in nixpkgs, feel free to upstream them.

[CI](.github/workflows/ci.yaml) evaluates the flake for every system and builds each package, with its tests, on every system it supports, against the pinned nixpkgs.

[bumpkin](https://github.com/74k1/bumpkin) opens version-bump PRs daily and CI builds each one; Dependabot keeps `flake.lock` and the workflow actions current.

Contributor conventions live in [`AGENTS.md`](AGENTS.md).

## License

Packaging and flake files are MIT ([`LICENSE`](LICENSE)).

Patches against copyleft software carry the upstream project's license.

## Acknowledgement

This repo is inspired by [tixpkgs](https://github.com/74k1/tixpkgs) by [74k1](https://github.com/74k1). Many thanks.

Third-party terms and attribution are in [`NOTICE`](NOTICE).
