# KiPI -- DC power-integrity and electro-thermal co-simulation tool for KiCad.
#
# Uses nixpkgs' PySide6 in place of PySide6-Essentials, builds Shewchuk's
# Triangle wrapper from source (shared with gerber2ems), and bundles pyamg
# 5.4.1 and pyvistaqt 0.14.2 so it runs on both Linux and macOS.
{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  qt6,
  runCommand,
  nix-update-script,
}:

let
  py = python3;
  pyPkgs = py.pkgs;

  triangle = pyPkgs.callPackage ../../ge/gerber2ems/triangle.nix { };
  pyamg = pyPkgs.callPackage ./pyamg.nix { };
  pyvistaqt = pyPkgs.callPackage ./pyvistaqt.nix { };
in
pyPkgs.buildPythonApplication (finalAttrs: {
  pname = "kipi";
  version = "1.0.3";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "drewsum";
    repo = "KiPI";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gBjQsZXveOdQif5HMBPaHp3KO8i2IWytb6bCPGmgNb0=";
  };

  build-system = [ pyPkgs.setuptools ];

  nativeBuildInputs = [ qt6.wrapQtAppsHook ];
  buildInputs = [
    qt6.qtbase
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    qt6.qtwayland
  ];
  dontWrapQtApps = true;

  # nixpkgs ships full `pyside6` instead of `PySide6-Essentials`.
  pythonRemoveDeps = [ "PySide6-Essentials" ];

  dependencies = [
    pyPkgs.pyside6
    pyPkgs.qtpy
    pyPkgs.pyvista
    pyvistaqt
    pyPkgs.numpy
    pyPkgs.shapely
    pyPkgs.scipy
    triangle
    pyamg
    pyPkgs.plotly
    pyPkgs.matplotlib
    pyPkgs.pyyaml
  ];

  preFixup = ''
    makeWrapperArgs+=("''${qtWrapperArgs[@]}")
  '';

  nativeCheckInputs = [
    pyPkgs.pytestCheckHook
    pyPkgs.pytest-timeout
    pyPkgs.pytest-xdist
  ];

  env = {
    MPLBACKEND = "Agg";
    QT_QPA_PLATFORM = "offscreen";
  };

  pytestFlags = [
    "-n"
    "auto"
  ];

  # Exercise the headless core, DC/AC solver, and accuracy suites in checkPhase;
  # GUI/launcher tests require a live windowing/KiCad environment.
  enabledTestPaths = [
    "tests/core"
    "tests/dc"
    "tests/ac"
    "tests/accuracy"
  ];

  # Requires optional `kicad-python` / `protobuf` IPC fixtures.
  disabledTestPaths = [ "tests/core/test_ci.py" ];

  # Sandbox cannot list host processes via `ps`.
  disabledTests = [ "test_lists_this_machines_processes" ];

  pythonImportsCheck = [
    "kipi"
    "kipi.dc"
    "kipi.ac"
  ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/kipi/LICENSE"
  '';

  passthru = {
    inherit
      triangle
      pyamg
      pyvistaqt
      ;
    updateScript = nix-update-script { };
    tests.cli =
      runCommand "kipi-cli-test"
        {
          nativeBuildInputs = [ finalAttrs.finalPackage ];
        }
        ''
          set -euo pipefail
          export HOME="$TMPDIR/home"
          export QT_QPA_PLATFORM=offscreen
          mkdir -p "$HOME"
          kipi --help | grep -qi "kipi"
          touch "$out"
        '';
  };

  meta = {
    description = "DC power-integrity analysis and electro-thermal co-simulation for KiCad";
    homepage = "https://github.com/drewsum/KiPI";
    changelog = "https://github.com/drewsum/KiPI/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "kipi";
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
