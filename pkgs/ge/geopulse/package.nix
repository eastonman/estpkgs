# GeoPulse -- self-hosted location history and timeline platform, repackaged
# from upstream's official prebuilt release artifacts (Quarkus GraalVM native
# backend + prebuilt Vue 3 frontend).
#
# Repackaging instead of building from source avoids GraalVM native-image
# memory/time costs and Maven FOD churn while still delivering native systemd
# integration without a container runtime. Upstream publishes per-release
# SHA256SUMS for every asset, which `passthru.updateScript` consumes directly.
{
  lib,
  stdenv,
  callPackage,
  fetchurl,
  autoPatchelfHook,
  zlib,
  cacert,
  curl,
  python3,
  writeShellApplication,
  # Upstream's default native builds target x86-64-v3 (AVX2) and armv8-a.
  # Set `compat = true` for older CPUs or KVM guests that do not expose AVX2
  # (x86-64-v2 / armv8-a+nolse).
  compat ? false,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (sources) version assets;
  system = stdenv.hostPlatform.system;
  backendKey = "${system}${lib.optionalString compat "-compat"}";

  releaseUrl =
    filename: "https://github.com/tess1o/GeoPulse/releases/download/v${version}/${filename}";

  backendAsset =
    assets.${backendKey}
      or (throw "geopulse: unsupported platform ${system} (compat=${lib.boolToString compat})");

  updateScript = writeShellApplication {
    name = "update-geopulse";
    runtimeInputs = [
      curl
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      python3 - <<'PY'
      import base64
      import json
      import os
      import pathlib
      import subprocess
      import sys

      API_URL = "https://api.github.com/repos/tess1o/GeoPulse/releases/latest"
      SOURCES_FILE = pathlib.Path("pkgs/ge/geopulse/sources.json")


      def curl_get(url: str) -> bytes:
          cmd = ["curl", "-fsSL"]
          token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
          if token and url.startswith("https://api.github.com/"):
              cmd += ["-H", f"Authorization: Bearer {token}"]
          cmd.append(url)
          return subprocess.check_output(cmd)


      def ver_key(v: str) -> tuple[int, ...]:
          return tuple(int(p) for p in v.split("."))


      def hex_to_sri(h: str) -> str:
          return "sha256-" + base64.b64encode(bytes.fromhex(h)).decode("ascii")


      release = json.loads(curl_get(API_URL))
      tag = release["tag_name"]
      if not tag.startswith("v"):
          sys.exit(f"geopulse update: unexpected release tag {tag!r}")
      new_version = tag.removeprefix("v")

      current = json.loads(SOURCES_FILE.read_text())
      old_version = current["version"]
      if ver_key(new_version) <= ver_key(old_version):
          print(f"geopulse: already up to date ({old_version})")
          sys.exit(0)

      sums_url = f"https://github.com/tess1o/GeoPulse/releases/download/{tag}/SHA256SUMS"
      sums_text = curl_get(sums_url).decode("utf-8")
      checksums: dict[str, str] = {}
      for line in sums_text.splitlines():
          line = line.strip()
          if not line:
              continue
          digest, filename = line.split(None, 1)
          checksums[filename.strip()] = digest

      expected = {
          "x86_64-linux": f"geopulse-backend-native-amd64-{new_version}",
          "x86_64-linux-compat": f"geopulse-backend-native-amd64-compat-{new_version}",
          "aarch64-linux": f"geopulse-backend-native-arm64-{new_version}",
          "aarch64-linux-compat": f"geopulse-backend-native-arm64-compat-{new_version}",
          "frontend": f"geopulse-frontend-{new_version}.tar.gz",
      }

      new_assets = {}
      for key, filename in expected.items():
          if filename not in checksums:
              sys.exit(f"geopulse update: {filename!r} missing from SHA256SUMS")
          new_assets[key] = {
              "filename": filename,
              "hash": hex_to_sri(checksums[filename]),
          }

      updated = {
          "version": new_version,
          "assets": new_assets,
      }
      SOURCES_FILE.write_text(json.dumps(updated, indent=2) + "\n")
      print(f"geopulse: updated {old_version} -> {new_version}")
      PY
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "geopulse";
  inherit version;

  backendSrc = fetchurl {
    url = releaseUrl backendAsset.filename;
    inherit (backendAsset) hash;
  };

  frontendSrc = fetchurl {
    url = releaseUrl assets.frontend.filename;
    inherit (assets.frontend) hash;
  };

  dontUnpack = true;
  # Stripping GraalVM native-image executables can break embedded metadata.
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 "${finalAttrs.backendSrc}" "$out/libexec/geopulse/geopulse-backend"

    mkdir -p "$out/bin"
    cat > "$out/bin/geopulse-backend" <<EOF
    #!${stdenv.shell}
    set -eu
    BIN="$out/libexec/geopulse/geopulse-backend"
    EOF
    cat >> "$out/bin/geopulse-backend" <<'EOF'
    # Match upstream's default native-image GC tuning; NATIVE_IMAGE_OPTS
    # replaces the defaults, while NATIVE_IMAGE_OPTS_EXTRA appends to them.
    GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT="''${GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT:--XX:MaximumHeapSizePercent=70 -XX:MaxNewSize=33554432 -XX:MaxHeapFree=8388608 -XX:+ExitOnOutOfMemoryError}"

    if [ "$#" -eq 0 ]; then
      export QUARKUS_HTTP_HOST="''${QUARKUS_HTTP_HOST:-127.0.0.1}"
      exec "$BIN" ''${NATIVE_IMAGE_OPTS:-$GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT} ''${NATIVE_IMAGE_OPTS_EXTRA:-}
    fi

    exec "$BIN" -Dquarkus.http.port=0 "$@"
    EOF
    chmod 755 "$out/bin/geopulse-backend"

    mkdir -p "$out/share/geopulse-ui"
    tar -xzf "${finalAttrs.frontendSrc}" -C "$out/share/geopulse-ui"

    # BSL 1.1 requires conspicuously displaying the license with every copy.
    install -Dm644 "${./LICENSE}" "$out/share/doc/geopulse/LICENSE"

    runHook postInstall
  '';

  passthru = {
    inherit updateScript;
    # The update script writes the compat hashes without fetching them; this
    # makes CI fetch and verify the compat backend too.
    tests = lib.optionalAttrs (!compat) {
      compat = callPackage ./package.nix { compat = true; };
    };
  };

  meta = {
    description = "Self-hosted location history and timeline platform (prebuilt native backend and web UI)";
    homepage = "https://geopulse.cc/";
    changelog = "https://github.com/tess1o/GeoPulse/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.bsl11;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "geopulse-backend";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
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
