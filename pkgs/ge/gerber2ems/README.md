# gerber2ems

[gerber2ems](https://github.com/antmicro/gerber2ems) runs PCB signal-integrity FDTD simulations from KiCad/Gerber production files using `openEMS`.

- **Binaries:** `gerber2ems`, `ems2png`, `ems2paraview` (requires `paraview` on `PATH` if used)
- **Runtime `gerbv` shim:** nixpkgs' `gerbv` depends on `gtk2` (marked broken on Linux and macOS), so this package wraps `gerber2ems` with a minimal `gerbv` drop-in (`gerbv-shim.py`) built on `gerbonara` and `resvg-py`. It renders the Edge_Cuts layer to the blue channel and copper layers to the green channel with atomic output and strict error checking.
- **Bundled Python dependencies:** packages `casefy`, `pyserde`, `triangle` (built with `-ffp-contract=off -fno-strict-aliasing` for Shewchuk's exact predicates on AArch64), `nanomesh` (with optional Jupyter-only `itkwidgets` stripped and [`nanomesh-dedup-vertices.patch`](nanomesh-dedup-vertices.patch) deduplicating coincident polygon vertices so Triangle never receives segments pointing at eliminated duplicate vertices), and `openEMS`/`CSXCAD` Python bindings.

## Usage

```sh
cd path/to/project   # contains fab/ and simulation.json
nix run github:eastonman/estpkgs#gerber2ems -- -a
```

## Tests

`nix build .#checks.<system>.gerber2ems-stub-short` runs `gerber2ems -a` end-to-end on upstream's `examples/stub_short` and checks the simulated `|Z0|` and `|S11|` in `ems/results/Port_0_data.csv` against the measured `vna.csv` reference.

## License & unfree dependency

- Upstream `gerber2ems` is Apache-2.0 (`$out/share/doc/gerber2ems/LICENSE`).
- `nanomesh` depends on Python `triangle`, which wraps Jonathan Richard Shewchuk's C `Triangle` library (non-commercial restriction; classified as **unfree**). Overlay consumers with `allowUnfree = false` must allow `triangle` via `allowUnfreePredicate`.
