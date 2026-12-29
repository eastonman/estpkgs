# openEMS -- open-source FDTD electromagnetic field solver (v0.37.0, headless).
#
# Intentionally overrides nixpkgs' older Linux-only `openems` (0.0.36) to
# provide v0.37.0 on both Linux and macOS without pulling in Octave, QCSXCAD,
# AppCSXCAD, hyp2mat, or MPI. Python bindings (`CSXCAD` and `openEMS`) are
# exposed via `passthru.{python-csxcad,python-openems,python,pythonModulesFor}`.
{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  cmake,
  ninja,
  tinyxml,
  hdf5-cpp,
  vtk,
  boost,
  zlib,
  python3,
  runCommand,
  nix-update-script,
}:

let
  fparser = callPackage ./fparser.nix { };
  csxcad = callPackage ./csxcad.nix { inherit fparser; };

  pythonModulesFor =
    py:
    let
      python-csxcad = py.pkgs.callPackage ./python-csxcad.nix { inherit csxcad; };
      python-openems = py.pkgs.callPackage ./python-openems.nix {
        inherit csxcad python-csxcad;
        openems = openemsPkg;
      };
    in
    {
      inherit python-csxcad python-openems;
    };

  openemsPkg = stdenv.mkDerivation (finalAttrs: {
    pname = "openems";
    version = "0.37.0";

    src = fetchFromGitHub {
      owner = "thliebig";
      repo = "openEMS";
      tag = "v${finalAttrs.version}";
      hash = "sha256-fV4OLx/2s4JQt6pQ3R7p9gjp9mdHpqLh+8cJL2ourdU=";
    };

    strictDeps = true;

    nativeBuildInputs = [
      cmake
      ninja
    ];

    buildInputs = [
      fparser
      csxcad
      tinyxml
      hdf5-cpp
      vtk
      boost
      zlib
    ];

    cmakeFlags = [
      (lib.cmakeFeature "FPARSER_ROOT_DIR" "${fparser}")
      (lib.cmakeFeature "CSXCAD_ROOT_DIR" "${csxcad}")
      (lib.cmakeFeature "CMAKE_INSTALL_LIBDIR" "lib")
    ];

    postInstall = ''
      install -Dm644 "$src/COPYING" "$out/share/doc/openems/COPYING"
    '';

    passthru =
      let
        defaultPy = pythonModulesFor python3;
        pythonEnv = python3.withPackages (_: [
          defaultPy.python-csxcad
          defaultPy.python-openems
        ]);
      in
      {
        inherit
          fparser
          csxcad
          pythonModulesFor
          ;
        inherit (defaultPy) python-csxcad python-openems;
        python = pythonEnv;

        updateScript = nix-update-script { };

        tests = {
          # End-to-end 50-ohm microstrip simulation + RPATH/linkage hygiene check.
          smoke =
            runCommand "openems-smoke-test"
              {
                nativeBuildInputs = [
                  finalAttrs.finalPackage
                  pythonEnv
                  stdenv.cc.bintools.bintools_bin
                ];
              }
              ''
                set -euo pipefail

                # 1. Verify CLI binary invokes and prints the expected version.
                #    openEMS exits 255 when invoked with no XML argument.
                (openEMS 2>&1 || true) | grep -F "openEMS" | grep -F "${finalAttrs.version}"

                # 2. Verify no host paths (/opt/homebrew, /usr/local, /Users, /home)
                #    leaked into native binaries or Cython extension libraries.
                check_refs() {
                  local file="$1"
                  local refs=""
                  ${
                    if stdenv.hostPlatform.isDarwin then
                      ''
                        refs=$(otool -L "$file"; otool -l "$file" | awk '/LC_RPATH/{f=2} f&&/path /{print $2; f=0}')
                      ''
                    else
                      ''
                        refs=$(readelf -d "$file" | grep -E 'NEEDED|RPATH|RUNPATH' || true)
                      ''
                  }
                  if printf '%s\n' "$refs" | grep -Eq '(/opt/homebrew|/usr/local|/Users/|/home/)'; then
                    echo "Forbidden host path reference in $file:" >&2
                    printf '%s\n' "$refs" >&2
                    exit 1
                  fi
                }

                check_refs "${finalAttrs.finalPackage}/bin/openEMS"
                check_refs "${finalAttrs.finalPackage}/bin/nf2ff"
                for so in "${defaultPy.python-csxcad}"/lib/python*/site-packages/CSXCAD/*.so \
                          "${defaultPy.python-openems}"/lib/python*/site-packages/openEMS/*.so; do
                  check_refs "$so"
                done

                # 3. Run a 10 mm ~50 ohm microstrip simulation and verify S21 & Z0 at 1.575 GHz.
                export MPLBACKEND=Agg
                python3 - <<'PY'
                import tempfile
                import numpy as np
                from CSXCAD import ContinuousStructure
                from openEMS import openEMS

                W, H, L, EPS = 0.38, 0.2104, 10.0, 4.4
                fmax = 6e9
                F = openEMS(NrTS=20000, EndCriteria=1e-4)
                F.SetGaussExcite(3.5e9, 2.5e9)
                F.SetBoundaryCond(["PML_8", "PML_8", "MUR", "MUR", "PEC", "MUR"])
                C = ContinuousStructure()
                F.SetCSX(C)
                m = C.GetGrid()
                m.SetDeltaUnit(1e-3)
                e = W / 2
                m.AddLine("y", [-e - 0.06, -e + 0.03, 0, e - 0.03, e + 0.06, -3, 3])
                m.SmoothMeshLines("y", 0.25, 1.4)
                m.AddLine("x", np.arange(-L / 2 - 3, L / 2 + 3.01, 0.25))
                m.AddLine("z", np.linspace(0, H, 5))
                m.AddLine("z", [3])
                m.SmoothMeshLines("z", 0.3, 1.4)

                s = C.AddMaterial("FR4", epsilon=EPS)
                s.AddBox([-L / 2 - 3, -3, 0], [L / 2 + 3, 3, H])
                cu = C.AddMetal("cu")
                x = L / 2 + 3
                p1 = F.AddMSLPort(
                    1, cu, [-x, -e, H], [-L / 2, e, 0], "x", "z",
                    excite=-1, FeedShift=0.75, MeasPlaneShift=2.0, priority=10,
                )
                p2 = F.AddMSLPort(
                    2, cu, [x, -e, H], [L / 2, e, 0], "x", "z",
                    MeasPlaneShift=2.0, priority=10,
                )
                cu.AddBox([-L / 2, -e, H], [L / 2, e, H], priority=10)

                with tempfile.TemporaryDirectory() as d:
                    F.Run(d, verbose=0, numThreads=4)
                    f = np.linspace(1e9, fmax, 201)
                    for p in (p1, p2):
                        p.CalcPort(d, f)

                i = int(np.argmin(np.abs(f - 1.575e9)))
                s21 = float(20 * np.log10(np.abs(p2.uf_ref / p1.uf_inc))[i])
                s11 = float(20 * np.log10(np.abs(p1.uf_ref / p1.uf_inc))[i])
                z = float(np.real(p1.Z_ref)[i])
                print(f"1.575 GHz: S21={s21:.2f} dB, S11={s11:.1f} dB, Z={z:.1f} ohm")
                assert abs(s21) < 0.3, f"unexpected S21: {s21}"
                assert 45.0 < z < 56.0, f"unexpected Z0: {z}"
                PY

                touch "$out"
              '';
        };
      };

    meta = {
      description = "Open-source FDTD electromagnetic field solver (headless, with Python bindings)";
      homepage = "https://www.openems.de/";
      changelog = "https://github.com/thliebig/openEMS/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Plus;
      sourceProvenance = [ lib.sourceTypes.fromSource ];
      mainProgram = "openEMS";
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
  });
in
openemsPkg
