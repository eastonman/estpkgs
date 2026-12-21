# Stack-Less Just-In-Time compiler (SLJIT) -- platform-independent low-level
# JIT compiler packaged as a static library.
#
# Upstream does not publish release tags and has no library install target: its
# GNUmakefile only builds test binaries, and its CMakeLists.txt is an incomplete
# helper that passes GNU-ld-only flags (-Wl,--stack,...) for a test executable.
# Following upstream's single-translation-unit design, we compile
# sljit_src/sljitLir.c directly into libsljit.a with -fPIC and install the
# headers under include/sljit/ alongside a pkg-config file.
{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  testers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "sljit";
  version = "0-unstable-2026-12-19";

  src = fetchFromGitHub {
    owner = "zherczeg";
    repo = "sljit";
    rev = "901c3dc5d3d8c3636d445b8e787d4a2115f981a0";
    hash = "sha256-fj4dQkJYkXuScFWli1SRuxY81iNYGjP/GS6ucwFWAWo=";
  };

  strictDeps = true;
  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    "$CC" -c -O2 -fPIC -I sljit_src sljit_src/sljitLir.c -o sljitLir.o
    "$AR" rcs libsljit.a sljitLir.o
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    "$CC" -O2 -I sljit_src -I test_src -DSLJIT_HAVE_CONFIG_PRE=1 \
      test_src/sljitMain.c test_src/sljitTest.c sljit_src/sljitLir.c \
      -o sljit_test -lm -lpthread
    ./sljit_test

    "$CC" -O2 -fshort-wchar -I sljit_src -I regex_src \
      regex_src/regexMain.c regex_src/regexJIT.c libsljit.a \
      -o regex_test -lm -lpthread
    ./regex_test
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib/pkgconfig" "$out/include/sljit" "$out/share/licenses/sljit"
    cp libsljit.a "$out/lib/"
    cp sljit_src/*.h "$out/include/sljit/"
    cp LICENSE "$out/share/licenses/sljit/"
    cat > "$out/lib/pkgconfig/sljit.pc" <<EOF
    prefix=$out
    includedir=\''${prefix}/include/sljit
    libdir=\''${prefix}/lib

    Name: sljit
    Description: Stack-Less JIT compiler library
    Version: ${finalAttrs.version}
    Cflags: -I\''${includedir}
    Libs: -L\''${libdir} -lsljit
    Libs.private: -lpthread
    EOF
    runHook postInstall
  '';

  passthru = {
    updateScript = nix-update-script {
      extraArgs = [ "--version=branch" ];
    };
    # The hand-written sljit.pc must resolve for consumers.
    tests.pkg-config = testers.hasPkgConfigModules { package = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Platform-independent low-level Stack-Less JIT compiler library";
    homepage = "https://zherczeg.github.io/sljit/";
    license = lib.licenses.bsd2;
    pkgConfigModules = [ "sljit" ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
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
