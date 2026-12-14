# geopulse

Self-hosted [GeoPulse](https://github.com/tess1o/GeoPulse) repackaged from upstream's official prebuilt release artifacts (Quarkus GraalVM native backend + static Vue 3 frontend) for native systemd deployments without a container runtime.

- **Binary:** `$out/bin/geopulse-backend` (wraps `$out/libexec/geopulse/geopulse-backend` with upstream's default `NATIVE_IMAGE_OPTS` GC tuning; passes `-Dquarkus.http.port=0` when invoked with CLI arguments)
- **Web UI:** `$out/share/geopulse-ui` (static assets for a reverse proxy such as nginx)
- **Compat build:** override with `pkgs.geopulse.override { compat = true; }` on CPUs or KVM guests without AVX2 (`x86-64-v2`) or ARMv8 LSE (`armv8-a+nolse`).

## Deployment requirements

1. **PostgreSQL with PostGIS:** GeoPulse requires PostgreSQL with the `postgis` extension enabled (`GEOPULSE_POSTGRES_URL` or `GEOPULSE_POSTGRES_{HOST,PORT,DB,USERNAME,PASSWORD}`). If you use GeoPulse's in-app backup UI, provide `pg_dump`/`pg_restore` on `PATH`.
2. **Encryption key:** provide a persistent 32-byte base64 key file (e.g. via `sops-nix`) matching upstream's `ai-encryption-key.txt` rather than running a keygen container.
3. **HTTP bind address:** `$out/bin/geopulse-backend` defaults `QUARKUS_HTTP_HOST` to `127.0.0.1` (port `8080` via `QUARKUS_HTTP_PORT`).
4. **Reverse proxy routing:**
   - Serve `$out/share/geopulse-ui` with SPA fallback (`try_files $uri $uri/ /index.html;`) and `Cache-Control: no-store` on `/index.html`, `/config.js`, `/sw.js`, `/registerSW.js`, and `/manifest.webmanifest`.
   - Serve `/config.js` containing `window.VUE_APP_CONFIG = { API_BASE_URL: '/api/v1' };`.
   - Map `*.mjs` to `application/javascript` so MapLibre's ES module worker starts.
   - Proxy `/api/` (and optionally `/mcp`) to `http://127.0.0.1:8080`, and optionally proxy/cache `/osm/tiles/` for OpenStreetMap tiles.

## License & attribution

- Upstream GeoPulse is licensed under **Business Source License 1.1** (Additional Use Grant: Personal Use; converts to AGPL-3.0-or-later four years after each version's publication). The full license text is installed at `$out/share/doc/geopulse/LICENSE`.
- Consumers with `allowUnfree = false` must allow `geopulse` via `allowUnfreePredicate`. Not affiliated with Oleksandr Chalyi / GeoPulse.
