# Agent Guidelines

Instructions for AI agents contributing to `estpkgs`.

## Commit messages

Use Conventional Commits:

```text
<type>(<scope>): <summary>
```

- **Types:** `feat`, `fix`, `docs`, `chore`, `refactor`
- **Scope:** package attribute name (`rybbit`, `telegram-macos`) or repository area (`ci`, `flake`, `readme`)
- **Summary:** imperative, lowercase, concise, no trailing period

Examples:

- `feat(rybbit): update to 2.10.0 and migrate to pnpm workspace`
- `feat(telegram-macos): package the native Swift client, 13.5.0`
- `fix(ci): fail on bumpkin errors and decouple rybbit npmDeps from patches`
- `docs(readme): make root README concise and move rybbit notes per-package`

Commits assisted by an LLM agent must include an `Assisted-by:` trailer naming the agent as it brands itself and the exact model ID, for example:

```text
Assisted-by: Claude Code (claude-opus-5-5)
```

Commits on `main` are GPG-signed; do not bypass signing (`--no-gpg-sign`).

## Untracked working material

Do **not** commit intermediate plans, design specs, scratch notes, build logs, or session summaries to git.

- Keep working plans/specs/notes in gitignored paths (e.g. `docs/superpowers/`, `*.log`, `.ref/`) or outside the repository.
- Tracked documentation (`README.md`, per-package `README.md`, comments) must describe current behavior concisely in present tense — no session journals, dated verification logs, or step-by-step history.

## Repository conventions

- **Packages only:** no NixOS or Home Manager modules. Place packages at `pkgs/<two letters>/<name>/package.nix` or `pkgs/<two letters>/<name>.nix` without shadowing existing `nixpkgs` attributes.
- **Keep root `README.md` concise:** add one row to the Packages table; put package-specific deployment or patch notes in `pkgs/<xy>/<name>/README.md`.
- **Update automation:** set `meta.maintainers` with `github = "eastonman"` so `bumpkin` discovers the package, and provide `passthru.updateScript` when upstream is not git-tag-based.
- **Unfree packages:** add the name to `allowUnfreePredicate` in `flake.nix` and say so in the package's Packages-table row.
- **Licenses travel with the output:** install upstream license/NOTICE files under `$out/share/doc/<name>/`, add third-party terms to the root `NOTICE`, and start every patch with a header (SPDX license, upstream, purpose) before the first `diff --git`.
- **Tests:** `nix flake check` builds every available package plus each package's `passthru.tests` and any derivation-valued `passthru.updateScript`; put variant builds and smoke tests there rather than in CI scripts.
- **CI & automation:** `ci.yaml` runs format/statix/deadnix, actionlint and zizmor, evaluates all systems, then runs `nix flake check` natively on `x86_64-linux`, `aarch64-linux` and `aarch64-darwin` (skipped for doc-only changes) and verifies telegram-macos's vendor signature; only `main` saves the Nix store cache, and a prune job keeps one entry per key prefix. `bumpkin.yaml` opens update PRs daily using `secrets.BUMPKIN_TOKEN` (a repo-scoped fine-grained PAT so PRs trigger CI natively without approval; the macOS leg handles macOS-only packages); it opens the PR even when the build fails, and fails its own job. Dependabot bumps actions and `flake.lock` weekly after a seven-day cooldown. Keep workflow details in workflow comments, not the README.
- **Formatting & checks:** before committing, run `nix fmt`, `statix check .`, `deadnix --fail .`, `nix flake check --no-build --all-systems`, and build the changed packages (`nix build .#checks.<system>.<name>`). Lint workflow changes with `actionlint` and `zizmor`.
