# CSXCAD -- C++ library to describe geometrical objects for openEMS.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  fparser,
  tinyxml,
  hdf5-cpp,
  cgal,
  vtk,
  boost,
  gmp,
  mpfr,
  eigen,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "csxcad";
  version = "0.7.0";

  src = fetchFromGitHub {
    owner = "thliebig";
    repo = "CSXCAD";
    tag = "v${finalAttrs.version}";
    hash = "sha256-F24MRMxfrBqRVLXyIR//PtV+lOanPY+Dif9UCFr/ji8=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  buildInputs = [
    fparser
    tinyxml
    hdf5-cpp
    cgal
    vtk
    boost
    gmp
    mpfr
    eigen
  ];

  cmakeFlags = [
    (lib.cmakeFeature "FPARSER_ROOT_DIR" "${fparser}")
    (lib.cmakeFeature "CMAKE_INSTALL_LIBDIR" "lib")
    (lib.cmakeBool "CSXCAD_BUILD_TESTS" finalAttrs.finalPackage.doCheck)
  ];

  doCheck = true;

  postInstall = ''
    install -Dm644 "$src/COPYING" "$out/share/doc/csxcad/COPYING"
  '';

  meta = {
    description = "C++ library to describe geometrical objects for openEMS";
    homepage = "https://github.com/thliebig/CSXCAD";
    license = lib.licenses.lgpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
