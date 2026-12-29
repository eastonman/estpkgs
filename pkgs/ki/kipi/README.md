# kipi

[KiPI](https://github.com/drewsum/KiPI) standalone DC/AC power-integrity and electro-thermal co-simulation application for KiCad boards.

- **Binary:** `kipi` (wrapped with Qt6 plugin paths via `wrapQtAppsHook`)
- **Bundled Python dependencies:** uses nixpkgs' `pyside6` (in place of `PySide6-Essentials`), builds `triangle` from source (shared with `gerber2ems`), and packages `pyamg` 5.4.1 (working on both Linux and `aarch64-darwin`) and `pyvistaqt` 0.14.2.

## Usage

```sh
nix run github:eastonman/estpkgs#kipi -- path/to/board.kicad_pcb
```

## Tests

- Build `checkPhase` runs KiPI's headless `tests/core`, `tests/dc`, `tests/ac`, and `tests/accuracy` suites (excluding tests that require `kicad-python`/`protobuf` or host process listings).
- `nix build .#checks.<system>.kipi-cli` verifies the wrapped `kipi --help` entry point runs cleanly.

## License & unfree dependency

- Upstream `KiPI` is GPL-3.0-or-later (`$out/share/doc/kipi/LICENSE`).
- Depends on Python `triangle`, which bundles Shewchuk's non-commercial C `Triangle` library (**unfree**). Overlay consumers with `allowUnfree = false` must allow `triangle` via `allowUnfreePredicate`.
