# Python bindings for openEMS.
{
  lib,
  buildPythonPackage,
  setuptools,
  cython,
  numpy,
  h5py,
  boost,
  csxcad,
  openems,
  python-csxcad,
}:

buildPythonPackage {
  pname = "openEMS";
  inherit (openems) version src;
  pyproject = true;

  sourceRoot = "${openems.src.name}/python";

  # 1. Strip Homebrew and /usr/local probes so no host paths leak into RPATH.
  # 2. Also add CSXCAD_INSTALL_PATH alongside OPENEMS_INSTALL_PATH since the
  #    two C++ libraries live in separate Nix store prefixes.
  # 3. Make bootstrap/find_package.py declare a plain "CSXCAD" requirement
  #    rather than trying to fetch CSXCAD from git or a sibling checkout.
  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail 'if platform.system() == "Darwin":' 'if False:' \
      --replace-fail 'local_prefix_list.append(pathlib.Path("/usr/local"))' 'pass' \
      --replace-fail 'local_prefix_list = []' \
        'local_prefix_list = [pathlib.Path(os.environ["CSXCAD_INSTALL_PATH"])] if "CSXCAD_INSTALL_PATH" in os.environ else []'

    substituteInPlace bootstrap/setuptools_build_meta_custom.py \
      --replace-fail 'orig_list += add_csxcad()' 'orig_list += ["CSXCAD"]'
  '';

  env = {
    OPENEMS_INSTALL_PATH = "${openems}";
    CSXCAD_INSTALL_PATH = "${csxcad}";
    OPENEMS_NOSCM = "1";
    SETUPTOOLS_SCM_PRETEND_VERSION = openems.version;
  };

  build-system = [
    setuptools
    cython
    python-csxcad
  ];

  buildInputs = [
    openems
    csxcad
    boost
  ];

  dependencies = [
    python-csxcad
    numpy
    h5py
  ];

  pythonImportsCheck = [ "openEMS" ];

  postInstall = ''
    install -Dm644 "../COPYING" "$out/share/doc/python-openems/COPYING"
  '';

  meta = {
    description = "Python interface for the openEMS FDTD electromagnetic field solver";
    homepage = "https://github.com/thliebig/openEMS";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
