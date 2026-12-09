# Telegram for macOS -- the native Swift client from macos.telegram.org, not the
# Qt-based `telegram-desktop` that nixpkgs carries.
#
# Upstream ships a signed .app bundle and nothing else: no source, no build
# system. The recipe therefore unpacks and renames, and must not touch the
# nested binaries -- `dontFixup` plus a plain copy keeps the vendor code
# signature valid (stripping it would make Gatekeeper reject the app).
#
# The bundle is installed as "Telegram Swift.app" on purpose: the shared
# ~/Applications/Home Manager Apps directory is keyed by basename, so an app
# called "Telegram.app" would collide with a `telegram-desktop` install. The
# name also matches what the community calls this client.
#
# Bumping: read the newest <item> in https://osx.telegram.org/updates/versions.xml
# -- `sparkle:shortVersionString` and `sparkle:version` are `version` and
# `build` below, and the `url` attribute next to them is the file to prefetch.
# There is no nix-update attribute path for it, so this is manual.
{
  lib,
  stdenv,
  fetchurl,
  unzip,
}:

let
  version = "13.5.0";
  build = "283714";
in
stdenv.mkDerivation {
  pname = "telegram-macos";
  inherit version;

  src = fetchurl {
    url = "https://osx.telegram.org/updates/Telegram-${version}.${build}.app.zip";
    hash = "sha256-q6Bp0tcEGo+b5tPqyhu2dgh00Jw28JAQg+/N6ET7GUM=";
  };

  # The archive holds a single "Telegram.app" tree; only the install name
  # changes, so upstream's bundle layout stays as shipped.
  sourceRoot = "Telegram.app";

  nativeBuildInputs = [ unzip ];

  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications/Telegram Swift.app"
    cp -R . "$out/Applications/Telegram Swift.app"
    runHook postInstall
  '';

  meta = {
    description = "Native macOS Telegram client written in Swift";
    homepage = "https://macos.telegram.org/";
    downloadPage = "https://macos.telegram.org/";
    license = lib.licenses.gpl2Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.platforms.darwin;
    mainProgram = "Telegram Swift";
  };
}
