# pyvistaqt -- Qt plotting interface for PyVista (dependency of KiPI).
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  setuptools,
  setuptools-scm,
  vcs-versioning,
  numpy,
  pyvista,
  qtpy,
  scooby,
  pyside6,
}:

buildPythonPackage (finalAttrs: {
  pname = "pyvistaqt";
  version = "0.14.2";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "pyvista";
    repo = "pyvistaqt";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Gyziz33tGBK04DlDBhFgO/PHMgV9upRcBI3u1MFq6Mg=";
  };

  env = {
    SETUPTOOLS_SCM_PRETEND_VERSION = finalAttrs.version;
    QT_QPA_PLATFORM = "offscreen";
  };

  build-system = [
    setuptools
    setuptools-scm
    vcs-versioning
  ];

  dependencies = [
    numpy
    pyvista
    qtpy
    scooby
  ];

  nativeCheckInputs = [ pyside6 ];

  pythonImportsCheck = [ "pyvistaqt" ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/pyvistaqt/LICENSE"
  '';

  meta = {
    description = "Qt plotting interface for PyVista";
    homepage = "https://qt.pyvista.org";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
