# Python bindings for CSXCAD.
{
  lib,
  buildPythonPackage,
  setuptools,
  cython,
  numpy,
  matplotlib,
  csxcad,
}:

buildPythonPackage {
  pname = "CSXCAD";
  inherit (csxcad) version src;
  pyproject = true;

  sourceRoot = "${csxcad.src.name}/python";

  # Upstream setup.py probes Homebrew and unconditionally adds /usr/local to
  # include_dirs/library_dirs/runtime_library_dirs. Strip both so no host paths
  # leak into the compiled extensions' RPATH.
  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail 'if platform.system() == "Darwin":' 'if False:' \
      --replace-fail 'local_prefix_list.append(pathlib.Path("/usr/local"))' 'pass'
  '';

  env = {
    CSXCAD_INSTALL_PATH = "${csxcad}";
    CSXCAD_NOSCM = "1";
    SETUPTOOLS_SCM_PRETEND_VERSION = csxcad.version;
  };

  build-system = [
    setuptools
    cython
  ];

  buildInputs = [
    csxcad
  ];

  dependencies = [
    numpy
    matplotlib
  ];

  pythonImportsCheck = [ "CSXCAD" ];

  postInstall = ''
    install -Dm644 "../COPYING" "$out/share/doc/python-csxcad/COPYING"
  '';

  meta = {
    description = "Python interface for the CSXCAD library";
    homepage = "https://github.com/thliebig/CSXCAD";
    license = lib.licenses.lgpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
