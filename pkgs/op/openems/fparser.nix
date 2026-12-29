# Function Parser for C++ (thliebig's fork) -- dependency of CSXCAD and openEMS.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
}:

stdenv.mkDerivation {
  pname = "fparser";
  version = "4.5.1";

  src = fetchFromGitHub {
    owner = "thliebig";
    repo = "fparser";
    rev = "4b9c845b449b520c4b8c5f23c74cd04820084f81";
    hash = "sha256-DGkSD1uka+QnRLwlYZh005t1NnAEA17FpWI7k2cwKPE=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_INSTALL_LIBDIR" "lib")
  ];

  postInstall = ''
    install -Dm644 "$src/docs/lgpl.txt" "$out/share/doc/fparser/lgpl.txt"
    install -Dm644 "$src/docs/gpl.txt" "$out/share/doc/fparser/gpl.txt"
  '';

  meta = {
    description = "C++ library for evaluating mathematical functions (openEMS fork)";
    homepage = "https://github.com/thliebig/fparser";
    license = lib.licenses.lgpl3Only;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
