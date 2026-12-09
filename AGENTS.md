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

Commits assisted by an LLM agent must include an `Assisted-by:` trailer identifying the agent/model, for example:

```text
Assisted-by: <agent> (<model>)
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
- **Formatting & checks:** run `nix fmt` before committing and verify package evaluation/builds (`nix build` / `nix eval`).
