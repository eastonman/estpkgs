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
# Driven by `passthru.updateScript` (there is no git tag / nix-update path).
{
  lib,
  stdenv,
  fetchurl,
  unzip,
  cacert,
  curl,
  python3,
  writeShellApplication,
}:

let
  version = "13.5.0";
  build = "283714";

  updateScript = writeShellApplication {
    name = "update-telegram-macos";
    runtimeInputs = [
      curl
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      python3 - <<'PY'
      import json
      import pathlib
      import re
      import subprocess
      import sys
      import xml.etree.ElementTree as ET

      SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
      FEED_URL = "https://osx.telegram.org/updates/versions.xml"
      PKG_FILE = pathlib.Path("pkgs/te/telegram-macos.nix")

      def ver_key(ver: str, bld: str) -> tuple[tuple[int, ...], int]:
          return (tuple(int(p) for p in ver.split(".")), int(bld))

      xml_bytes = subprocess.check_output(["curl", "-fsSL", FEED_URL])
      root = ET.fromstring(xml_bytes)

      candidates = []
      for enc in root.findall("./channel/item/enclosure"):
          if enc.attrib.get("forbidden") == "true":
              continue
          ver = enc.attrib.get(f"{{{SPARKLE}}}shortVersionString")
          bld = enc.attrib.get(f"{{{SPARKLE}}}version")
          url = enc.attrib.get("url")
          if ver and bld and url:
              candidates.append((ver_key(ver, bld), ver, bld, url))

      if not candidates:
          sys.exit("telegram-macos update: no valid enclosure found in versions.xml")

      _, new_version, new_build, url = max(candidates, key=lambda c: c[0])
      expected_url = f"https://osx.telegram.org/updates/Telegram-{new_version}.{new_build}.app.zip"
      if url != expected_url:
          sys.exit(f"telegram-macos update: unexpected url {url!r} (expected {expected_url!r})")

      text = PKG_FILE.read_text()
      old_version_m = re.search(r'^\s*version = "([^"]+)";$', text, re.MULTILINE)
      old_build_m = re.search(r'^\s*build = "([^"]+)";$', text, re.MULTILINE)
      if not old_version_m or not old_build_m:
          sys.exit("telegram-macos update: could not locate version/build in package file")

      old_version, old_build = old_version_m.group(1), old_build_m.group(1)
      if ver_key(new_version, new_build) <= ver_key(old_version, old_build):
          print(f"telegram-macos: already up to date ({old_version}.{old_build})")
          sys.exit(0)

      prefetch = json.loads(
          subprocess.check_output(
              ["nix", "--extra-experimental-features", "nix-command", "store", "prefetch-file", "--json", url]
          )
      )
      new_hash = prefetch["hash"]

      for pattern, repl, label in [
          (r'^(\s*version = )"[^"]+";$', rf'\g<1>"{new_version}";', "version"),
          (r'^(\s*build = )"[^"]+";$', rf'\g<1>"{new_build}";', "build"),
          (r'^(\s*hash = )"sha256-[^"]+";$', rf'\g<1>"{new_hash}";', "hash"),
      ]:
          text, count = re.subn(pattern, repl, text, count=1, flags=re.MULTILINE)
          if count != 1:
              sys.exit(f"telegram-macos update: failed to replace {label}")

      PKG_FILE.write_text(text)
      print(f"telegram-macos: updated {old_version}.{old_build} -> {new_version}.{new_build}")
      PY
    '';
  };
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

  passthru = {
    inherit updateScript;
  };

  meta = {
    description = "Native macOS Telegram client written in Swift";
    homepage = "https://macos.telegram.org/";
    downloadPage = "https://macos.telegram.org/";
    license = lib.licenses.gpl2Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.platforms.darwin;
    mainProgram = "Telegram Swift";
    # Not in nixpkgs' maintainer list on purpose: this repository's own entry.
    maintainers = [
      {
        name = "EastonMan";
        github = "eastonman";
        email = "me@eastonman.com";
      }
    ];
  };
}
