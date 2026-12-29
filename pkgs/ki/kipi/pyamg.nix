# PyAMG 5.4.1 -- Algebraic Multigrid Solvers in Python.
#
# Packaged here because nixpkgs' pyamg 5.3.0 is marked broken on Darwin.
# 5.4.1 migrated to meson-python and supports Python 3.10-3.14 on Linux and macOS.
{
  lib,
  buildPythonPackage,
  fetchPypi,
  meson-python,
  ninja,
  pybind11,
  versioningit,
  numpy,
  scipy,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "pyamg";
  version = "5.4.1";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-tYKc45aHZVzmjbRBXJPuFxBWu05B57eY705un5+Tvq4=";
  };

  build-system = [
    meson-python
    ninja
    pybind11
    numpy
    versioningit
  ];

  dependencies = [
    numpy
    scipy
  ];

  nativeCheckInputs = [ pytestCheckHook ];

  # Remove source tree so pytest imports the compiled extension from site-packages.
  preCheck = ''
    rm -rf pyamg
  '';

  # Run a representative fast subset during build (full suite takes several minutes).
  pytestFlags = [
    "--pyargs"
    "pyamg.classical.tests.test_classical"
    "pyamg.tests.test_blackbox"
  ];

  pythonImportsCheck = [
    "pyamg"
    "pyamg.amg_core.evolution_strength"
  ];

  postInstall = ''
    install -Dm644 LICENSE.txt "$out/share/doc/pyamg/LICENSE.txt"
  '';

  meta = {
    description = "Algebraic Multigrid Solvers in Python";
    homepage = "https://github.com/pyamg/pyamg";
    changelog = "https://github.com/pyamg/pyamg/blob/v${finalAttrs.version}/changelog.md";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
