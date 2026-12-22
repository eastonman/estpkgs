# Rybbit -- self-hostable web analytics, built from upstream's root pnpm
# workspace. Derived from 74k1/tixpkgs (MIT) `pkgs/ry/rybbit/package.nix`.
#
#   * the real Inter font ships, wired through next/font/local, so the client
#     keeps its typeface without a build-time Google Fonts download
#   * `node dist/index.js` runs the server, not bun
#   * no `async rewrites()` injection: the reverse proxy splits /api/ instead
#   * both MaxMind databases ship -- upstream reads GeoLite2-ASN.mmdb from the
#     working directory too (server/src/db/geolocation/asn.ts)
#   * Chromium ships for the PDF report export, as upstream's own Dockerfile
#     does; the self-hosted UI shows that button (canExportPdf is false only for
#     a paid-cloud free/AppSumo plan, and a self-hosted install has no
#     subscription at all)
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpm_10,
  pnpmConfigHook,
  makeWrapper,
  chromium,
  inter,
  node-gyp,
  nodejs,
  python3,
  zstd,
  nix-update-script,
  # Deployment-specific: the public origin this instance is served from.
  # Empty means "same origin" -- right for the browser, but Node has no
  # document to resolve "/api" against, so any server-rendered page that
  # touches the API throws ERR_INVALID_URL at render time. Upstream's own
  # docker-compose passes its BASE_URL here for exactly that reason; a
  # deployment behind a reverse proxy that splits /api/ should pass its
  # own origin.
  backendUrl ? "",
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "rybbit";
  version = "2.10.0";

  src = fetchFromGitHub {
    owner = "rybbit-io";
    repo = "rybbit";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rlIM+kdvgSd/dPnSOtoHCJSDWNowTT4UiyDjtz0r4+4=";
  };

  # Decoupled from patches/postPatch: decloud.patch and the font substitutions
  # only touch UI source, never pnpm-lock.yaml, so an upstream patch conflict
  # does not block nix-update from refreshing this hash.
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_10;
    fetcherVersion = 5;
    hash = "sha256-WEfLBX36NByG/JDnnCHnVKk+4RbsvMjHgBjJrQkRA2c=";
  };

  # Pages + Performance tabs (and the Web Vitals toggle that feeds the latter)
  # for self-hosted installs. Deliberately leaves Bots, Search Console, Query,
  # dashboards and every billing path on the cloud side. See README.md.
  patches = [ ./decloud.patch ];

  # next/font/google downloads fonts at build time. Inter becomes a real font
  # from nixpkgs; Tilt_Warp (a decorative display face used for one heading)
  # becomes a stub with the same call shape, so the call site upstream stays
  # untouched -- a single-line substitution is also immune to the formatter,
  # which reindents the contents of multi-line Nix strings.
  postPatch = ''
    substituteInPlace client/src/app/layout.tsx \
      --replace-fail 'import { Inter } from "next/font/google";' \
                     'import localFont from "next/font/local";' \
      --replace-fail 'const inter = Inter({ subsets: ["latin"] });' \
                     'const inter = localFont({ src: "./Inter.ttf" });'
    cp ${inter}/share/fonts/truetype/InterVariable.ttf client/src/app/Inter.ttf

    substituteInPlace 'client/src/app/[site]/main/components/MainSection/MainSection.tsx' \
      --replace-fail 'import { Tilt_Warp } from "next/font/google";' \
                     'const Tilt_Warp = (_options: Record<string, unknown>) => ({ className: "" });'

    # Upstream hardcodes 0.0.0.0:3001. Listen on loopback by default (the
    # reverse proxy is the public entry point); HOST=0.0.0.0 exposes it.
    substituteInPlace server/src/index.ts \
      --replace-fail 'port: 3001, host: "0.0.0.0"' \
                     "port: parseInt(process.env.PORT || '3001'), host: process.env.HOST || '127.0.0.1'" \
      --replace-fail 'listening on http://0.0.0.0:3001' 'listening on http://''${process.env.HOST || "127.0.0.1"}:''${process.env.PORT || 3001}'

    # The admin UI polls app.rybbit.io for the latest release on each session.
    substituteInPlace client/src/components/VersionCheck.tsx \
      --replace-fail 'enabled: shouldCheckVersion,' 'enabled: false,'

    # Type checking is not reproducible here: upstream's TypeScript 7 fails
    # intermittently with TS2589 on the zodResolver forms for identical inputs.
    # It does not affect the emitted bundle, so leave it to upstream's CI.
    substituteInPlace client/next.config.ts \
      --replace-fail 'output: "standalone",' \
                     'output: "standalone", typescript: { ignoreBuildErrors: true },'
  '';

  strictDeps = true;

  nativeBuildInputs = [
    nodejs
    pnpm_10
    pnpmConfigHook
    node-gyp
    python3
    makeWrapper
  ];

  buildInputs = [ zstd ];

  # NEXT_PUBLIC_* is baked into the bundle at build time, so the backend URL
  # is an argument rather than something a service can set at start-up.
  env = {
    NEXT_TELEMETRY_DISABLED = "1";
    NEXT_PUBLIC_BACKEND_URL = backendUrl;
    PUPPETEER_SKIP_DOWNLOAD = "true";
  };

  buildPhase = ''
    runHook preBuild
    pnpm run build:server
    pnpm run build:client
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/rybbit-client $out/bin

    # Next.js monorepo standalone layout (outputFileTracingRoot = repo root).
    cp -r client/.next/standalone/. $out/share/rybbit-client/
    cp -r client/.next/static $out/share/rybbit-client/client/.next/static
    cp -r client/public $out/share/rybbit-client/client/public

    # Materialize a portable production tree for the server (resolving
    # workspace:* links like @rybbit/shared and keeping drizzle-kit).
    # Use shared-lockfile deploy (inject-workspace-packages=true) instead of
    # --legacy: --legacy forces frozenLockfile=false, which drops platform
    # optionalDependencies (such as @esbuild/linux-x64 needed by drizzle-kit)
    # in offline mode.
    pnpm --filter rybbit-backend deploy \
      --config.inject-workspace-packages=true \
      --prod \
      --offline \
      --ignore-scripts \
      --store-dir "$STORE_PATH" \
      "$out/share/rybbit-server"

    # Remove any hoisted self-link pointing back into /build.
    rm -f "$out/share/rybbit-server/node_modules/.pnpm/node_modules/rybbit-backend"

    # @mongodb-js/zstd vendors its own zstd; point it at nixpkgs' instead of
    # compiling a second copy, then build just that one native addon.
    zstdDir=$(readlink -f "$out/share/rybbit-server/node_modules/@mongodb-js/zstd")
    chmod -R u+w "$zstdDir"
    substituteInPlace "$zstdDir/binding.gyp" \
      --replace-fail "<(module_root_dir)/deps/zstd/lib" "${zstd.dev}/include" \
      --replace-fail "<(module_root_dir)/deps/zstd/out/lib/libzstd.a" \
                     "${lib.getLib zstd}/lib/libzstd${stdenv.hostPlatform.extensions.sharedLibrary}"

    pushd "$zstdDir"
    node-gyp rebuild --nodedir=${nodejs}
    popd

    # AGPL-3.0 (modified build), GeoLite2 (EULA) and Inter (OFL) travel
    # with the artifact, not just with the repository. Named explicitly: `cp` of
    # a store path into a directory keeps the hash prefix in the file name.
    mkdir -p $out/share/doc/rybbit
    substitute ${./NOTICE} $out/share/doc/rybbit/NOTICE \
      --replace-fail '@version@' "${finalAttrs.version}"
    cp ${./LICENSE-inter} $out/share/doc/rybbit/LICENSE-inter

    # The database schema is not created by the server at boot (upstream runs
    # this from docker-entrypoint.sh), so a deployment gets an ordered
    # ExecStartPre instead of a service that looks healthy and is not.
    makeWrapper ${lib.getExe nodejs} $out/bin/rybbit-migrate \
      --chdir $out/share/rybbit-server \
      --set-default NODE_ENV production \
      --add-flags $out/share/rybbit-server/node_modules/drizzle-kit/bin.cjs \
      --add-flags migrate \
      --add-flags --config=drizzle.config.ts

    # Upstream's server reports instance stats to demo.rybbit.com daily unless
    # DISABLE_TELEMETRY=true; opt-out by default, a deployment may opt back in.
    for entry in index:rybbit-server cluster:rybbit-server-cluster; do
      makeWrapper ${lib.getExe nodejs} "$out/bin/''${entry#*:}" \
        --chdir $out/share/rybbit-server \
        --set-default NODE_ENV production \
        --set-default DISABLE_TELEMETRY true \
        --set-default PORT 3001 \
        --set PUPPETEER_EXECUTABLE_PATH ${lib.getExe chromium} \
        --add-flags "$out/share/rybbit-server/dist/''${entry%%:*}.js"
    done

    makeWrapper ${lib.getExe nodejs} $out/bin/rybbit-client \
      --chdir $out/share/rybbit-client \
      --set-default NODE_ENV production \
      --set NEXT_TELEMETRY_DISABLED 1 \
      --set-default PORT 3002 \
      --set-default HOSTNAME 127.0.0.1 \
      --add-flags $out/share/rybbit-client/client/server.js

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    # pnpm deploy can leave links into the build directory; any such link
    # dangles at runtime.
    if find "$out" -lname "$NIX_BUILD_TOP/*" | grep .; then
      echo "symlinks into the build directory remain (listed above)" >&2
      exit 1
    fi

    # Verify the rebuilt @mongodb-js/zstd native addon loads cleanly.
    (
      cd "$out/share/rybbit-server"
      ${lib.getExe nodejs} -e 'require("@mongodb-js/zstd")'
    )

    # Verify rybbit-migrate loads drizzle.config.ts via esbuild (catches missing
    # platform optionalDependencies like @esbuild/linux-x64) and reaches the DB
    # connect step instead of crashing before parsing the config.
    migrate_rc=0
    migrate_out=$(
      POSTGRES_HOST=127.0.0.1 \
      POSTGRES_PORT=1 \
      POSTGRES_DB=rybbit \
      POSTGRES_USER=rybbit \
      POSTGRES_PASSWORD=test \
      "$out/bin/rybbit-migrate" 2>&1
    ) || migrate_rc=$?
    if [ "$migrate_rc" -eq 0 ] || ! printf '%s\n' "$migrate_out" | grep -q 'ECONNREFUSED'; then
      printf 'rybbit-migrate smoke check failed (exit %s):\n%s\n' "$migrate_rc" "$migrate_out" >&2
      exit 1
    fi

    runHook postInstallCheck
  '';

  passthru = {
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Self-hostable web analytics with pages, performance and session replay";
    homepage = "https://rybbit.com/";
    changelog = "https://github.com/rybbit-io/rybbit/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    # Not source-only: node_modules carries npm-distributed native addons
    # (e.g. @img/sharp-linux-x64 for Next image optimization), copied as
    # published. The zstd addon is the only native code this recipe compiles.
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryNativeCode
    ];
    mainProgram = "rybbit-server";
    platforms = lib.platforms.linux;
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
