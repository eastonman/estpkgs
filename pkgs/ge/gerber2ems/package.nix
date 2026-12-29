# gerber2ems -- PCB signal-integrity EM simulations from Gerber files using openEMS.
#
# Bundles a minimal `gerbv` shim built on `gerbonara` + `resvg-py` so it runs
# identically on Linux and macOS without nixpkgs' broken gtk2-based `gerbv`.
{
  lib,
  fetchFromGitHub,
  openems,
  python3,
  runCommand,
  nix-update-script,
}:

let
  py = python3;
  pyPkgs = py.pkgs;

  casefy = pyPkgs.callPackage ./casefy.nix { };
  pyserde = pyPkgs.callPackage ./pyserde.nix { inherit casefy; };
  triangle = pyPkgs.callPackage ./triangle.nix { };
  nanomesh = pyPkgs.callPackage ./nanomesh.nix { inherit triangle; };
  openemsPy = openems.pythonModulesFor py;

  gerbvPython = py.withPackages (ps: [
    ps.gerbonara
    ps.resvg-py
    ps.pillow
    ps.numpy
  ]);

  gerbvShim = runCommand "gerbv-shim" { } ''
    mkdir -p "$out/bin"
    substitute ${./gerbv-shim.py} "$out/bin/gerbv" \
      --replace-fail '#!/usr/bin/env python3' '#!${gerbvPython}/bin/python3'
    chmod +x "$out/bin/gerbv"
  '';
in
pyPkgs.buildPythonApplication (finalAttrs: {
  pname = "gerber2ems";
  version = "0.99.0-unstable-2026-12-28";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "antmicro";
    repo = "gerber2ems";
    rev = "487f5478ff29cb54a08aacdbd948753000ba0773";
    hash = "sha256-rkHOY/cEpvNjdw79osEqWj3aszb+B0OOmEPmslnbIDc=";
  };

  env.SETUPTOOLS_SCM_PRETEND_VERSION = "0.99.0";

  build-system = [
    pyPkgs.setuptools
    pyPkgs.setuptools-scm
  ];

  # Upstream pins exact versions (`==`) for nearly every dependency.
  pythonRelaxDeps = true;

  dependencies = [
    openemsPy.python-csxcad
    openemsPy.python-openems
    pyPkgs.numpy
    pyPkgs.matplotlib
    pyPkgs.coloredlogs
    nanomesh
    pyPkgs.scikit-rf
    pyPkgs.pillow
    pyPkgs.scipy
    pyserde
    pyPkgs.pyyaml
    pyPkgs.vtk
    pyPkgs.typer
  ];

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      openems
      gerbvShim
    ])
  ];

  pythonImportsCheck = [
    "gerber2ems"
    "ems2png"
    "ems2paraview"
  ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/gerber2ems/LICENSE"
  '';

  passthru = {
    inherit
      casefy
      pyserde
      triangle
      nanomesh
      gerbvShim
      ;

    updateScript = nix-update-script {
      extraArgs = [ "--version=branch" ];
    };

    tests = {
      # Run upstream's `examples/stub_short` end-to-end and verify simulated
      # impedance & S-parameters against the measured `vna.csv` reference.
      stub-short =
        runCommand "gerber2ems-stub-short-test"
          {
            nativeBuildInputs = [
              finalAttrs.finalPackage
              (py.withPackages (ps: [ ps.numpy ]))
            ];
          }
          ''
            set -euo pipefail
            export HOME="$TMPDIR/home"
            export MPLBACKEND=Agg
            mkdir -p "$HOME" work
            cp -r "${finalAttrs.src}/examples/stub_short/." work/
            chmod -R u+w work

            (
              cd work
              gerber2ems -a
            )

            # Verify expected outputs and compare simulated |Z0| & |S11| against vna.csv.
            python3 - work <<'PY'
            import csv
            import pathlib
            import sys
            import numpy as np

            work = pathlib.Path(sys.argv[1])
            results = work / "ems" / "results"
            assert results.is_dir(), f"missing results dir: {results}"

            port0_csv = results / "Port_0_data.csv"
            s2p = results / "data_se.s2p"
            pngs = sorted(p.name for p in results.glob("*.png"))
            assert port0_csv.is_file(), f"missing {port0_csv}"
            assert s2p.is_file(), f"missing {s2p}"
            assert pngs, "no result plot PNGs produced"

            # Load simulated Port_0_data.csv:
            # Frequency [MHz], |S0-0|, |S1-0|, Arg(S0-0), Arg(S1-0), Delay..., |Z0| [Ohm], Arg(Z0) [rad]
            sim_rows = []
            with port0_csv.open() as f:
                header = [h.strip() for h in next(csv.reader(f))]
                for row in csv.reader(f):
                    if row:
                        sim_rows.append([float(x) for x in row])
            sim = np.array(sim_rows)
            freq_idx = 0
            s11_idx = header.index("|S0-0| [-]")
            s21_idx = header.index("|S1-0| [-]")
            z0_idx = header.index("|Z0| [Ohm]")

            sim_freq = sim[:, freq_idx]
            sim_s11 = sim[:, s11_idx]
            sim_s21 = sim[:, s21_idx]
            sim_z = sim[:, z0_idx]
            assert sim_freq.size > 100
            assert np.all(np.isfinite(sim_s11)) and np.all(np.isfinite(sim_s21)) and np.all(np.isfinite(sim_z))
            assert sim_s11.max() < 1.15 and sim_s21.max() < 1.15, "unphysical S-parameter magnitude"

            # Load measured VNA data: Freq (MHz), re(S11), im(S11), re(Z), im(Z)
            vna_rows = []
            with (work / "vna.csv").open() as f:
                next(csv.reader(f))
                for row in csv.reader(f):
                    if row:
                        vna_rows.append([float(x) for x in row])
            vna = np.array(vna_rows)
            vna_freq = vna[:, 0]
            vna_s11 = np.hypot(vna[:, 1], vna[:, 2])
            vna_z = np.hypot(vna[:, 3], vna[:, 4])

            # Compare over the shared band (200 MHz - 3500 MHz, matching simulation.json interface).
            mask = (vna_freq >= max(sim_freq[0], 200.0)) & (vna_freq <= min(sim_freq[-1], 3500.0))
            sim_z_interp = np.interp(vna_freq[mask], sim_freq, sim_z)
            sim_s11_interp = np.interp(vna_freq[mask], sim_freq, sim_s11)
            z_mae = float(np.mean(np.abs(sim_z_interp - vna_z[mask])))
            z_med = float(np.median(sim_z_interp))
            vna_z_med = float(np.median(vna_z[mask]))
            s11_mae = float(np.mean(np.abs(sim_s11_interp - vna_s11[mask])))
            print(
                f"stub_short vs VNA (0.2-3.5 GHz): "
                f"sim median |Z0|={z_med:.1f} ohm (VNA {vna_z_med:.1f} ohm, MAE {z_mae:.1f} ohm), "
                f"|S11| MAE={s11_mae:.3f}, PNGs={len(pngs)}"
            )
            assert abs(z_med - vna_z_med) < 5.0, (
                f"median |Z0| {z_med:.1f} ohm deviates from VNA {vna_z_med:.1f} ohm"
            )
            assert z_mae < 8.0, f"impedance MAE vs VNA too high: {z_mae:.1f} ohm"
            assert s11_mae < 0.12, f"|S11| MAE vs VNA too high: {s11_mae:.3f}"
            PY

            touch "$out"
          '';
    };
  };

  meta = {
    description = "Perform PCB signal-integrity EM simulations from Gerber files using openEMS";
    homepage = "https://github.com/antmicro/gerber2ems";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "gerber2ems";
    platforms = lib.platforms.unix;
    # Not in nixpkgs' maintainer list on purpose: this repository's own entry.
    maintainers = [
      {
        name = "EastonMan";
        github = "eastonman";
        email = "me@eastonman.com";
      }
    ];
  };
})
