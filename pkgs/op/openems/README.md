# openems

Headless [openEMS](https://www.openems.de/) FDTD electromagnetic field solver (`v0.37.0`) built from source with [CSXCAD](https://github.com/thliebig/CSXCAD) (`v0.7.0`), [fparser](https://github.com/thliebig/fparser) (`4.5.1`), and Cython Python bindings (`CSXCAD`, `openEMS`).

Intentionally overrides nixpkgs' older Linux-only `openems` (`0.0.36`) to support `aarch64-darwin`, `x86_64-linux`, and `aarch64-linux` without Octave, AppCSXCAD, QCSXCAD, hyp2mat, or MPI.

- **Binaries:** `openEMS`, `nf2ff`
- **Python environment:** `pkgs.openems.python` (a `python3` environment with `CSXCAD` and `openEMS` preinstalled)
- **Python modules:** `pkgs.openems.python-csxcad`, `pkgs.openems.python-openems`, or `pkgs.openems.pythonModulesFor python313` for a different interpreter
- **C++ libraries:** `pkgs.openems.fparser`, `pkgs.openems.csxcad`

## Usage

```sh
# Run the FDTD solver CLI
nix run github:eastonman/estpkgs#openems -- simulation.xml

# Run a Python script using CSXCAD and openEMS
nix run github:eastonman/estpkgs#openems.python -- script.py
```

In a Nix flake/shell, add `pkgs.openems` for the CLI and either `pkgs.openems.python` or `pkgs.python3.withPackages (_: [ pkgs.openems.python-csxcad pkgs.openems.python-openems ])`.

> [!TIP]
> For small-to-medium FDTD meshes, explicitly passing `numThreads` (e.g., `4`) often outperforms using all CPU cores because of per-timestep synchronization overhead.

## Tests

`nix build .#checks.<system>.openems-smoke` verifies the `openEMS` CLI version, checks binaries and Cython `.so` extensions for leaked host paths (`/opt/homebrew`, `/usr/local`, `/Users`, `/home`), and runs a 10 mm 50 Ω microstrip simulation verifying `S21` and `Z0` at 1.575 GHz.

## License

- `openEMS`: GPL-3.0-or-later (`$out/share/doc/openems/COPYING`)
- `CSXCAD`: LGPL-3.0-or-later (`$out/share/doc/csxcad/COPYING`)
- `fparser`: LGPL-3.0-only (`$out/share/doc/fparser/lgpl.txt`)
