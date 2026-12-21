# rybbit

Self-hosted [Rybbit](https://github.com/rybbit-io/rybbit) built from source (upstream root `pnpm` workspace) rather than container images, with a minimal patch unlocking select self-hosted UI features.

- **Binaries:** `rybbit-server`, `rybbit-server-cluster`, `rybbit-client`, `rybbit-migrate`
- **Closure:** ~2.7 GiB (mostly Chromium, required for self-hosted **Export as PDF Report**)
- **Patch ([`decloud.patch`](decloud.patch)):** adds `IS_UNLOCKED = true` to expose sidebar **Pages** and **Performance** plus the **Web Vitals** toggle in Site Settings (new events only; no backfill). Bots, Google Search Console, and all billing/subscription paths remain behind `IS_CLOUD`.

## Deployment requirements

1. **Bake the public origin into the client build:**
   ```nix
   pkgs.rybbit.override { backendUrl = "https://analytics.example.com"; }
   ```
   `NEXT_PUBLIC_BACKEND_URL` is inlined at build time. Leaving `backendUrl = ""` causes Node SSR to throw `ERR_INVALID_URL` on `/api/auth/get-session`.
2. **Run migrations before starting the server:** run `rybbit-migrate` as `ExecStartPre` or an ordered oneshot with the same PostgreSQL environment as `rybbit-server`.
3. **Provide runtime environment variables:** `POSTGRES_{HOST,PORT,DB,USER,PASSWORD}`, `CLICKHOUSE_{HOST,DB,PASSWORD}` (`CLICKHOUSE_HOST` is an HTTP URL), `REDIS_{HOST,PORT,PASSWORD}`, `BETTER_AUTH_SECRET`, `BASE_URL`, and `DISABLE_SIGNUP=true` once the first account exists (enforced at runtime via `/api/config`).
4. **Provide writable `HOME` / cache / tmp** for Chromium profiles and Next.js caches.
5. **Split traffic at the reverse proxy:** route `/api/*` and OAuth discovery paths to `rybbit-server` (`127.0.0.1:3001`, `trustProxy`), and everything else to `rybbit-client` (`127.0.0.1:3002`). Set `HOST=0.0.0.0` on `rybbit-server` only if the proxy runs on another host, and firewall the port.

## Privacy defaults

- `rybbit-server` sets `DISABLE_TELEMETRY=true` by default, which stops upstream's daily instance report (instance ID, version, row counts) to `demo.rybbit.com`. Set `DISABLE_TELEMETRY=false` to opt back in.
- The admin UI's release check against `app.rybbit.io` is disabled at build time.

## Known limitations

- Next.js attempts to write optimized images under `.next/cache/images` in the read-only Nix store; images still serve, but cache-write failures are logged and not persisted across restarts.
- Bundled MaxMind GeoLite2 databases are vendored upstream and only refresh on version bumps. The GeoLite2 EULA asks users to keep the data current; point Rybbit at a fresher copy if that matters for your deployment.

## License & attribution

- Upstream Rybbit is AGPL-3.0; this package ships a **modified** build (see [`NOTICE`](NOTICE), installed under `$out/share/doc/rybbit/`). Not affiliated with rybbit-io.
- AGPL-3.0 §13: an instance that serves this modified build to remote users must offer them its Corresponding Source — the upstream tag plus this repository (for example, a link to `pkgs/ry/rybbit/` at the deployed revision).
- Bundled third-party assets: GeoLite2 data by MaxMind ([GeoLite2 EULA](https://www.maxmind.com/en/geolite2/eula), incorporating CC BY-SA 4.0) and Inter (SIL OFL 1.1, [`LICENSE-inter`](LICENSE-inter)).
- Originally derived from [74k1/tixpkgs](https://github.com/74k1/tixpkgs) (MIT); copyright remains with its authors.
