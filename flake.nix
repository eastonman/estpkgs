{
  description = "EastonMan's own Nix packages: the things nixpkgs does not carry";

  # Deliberately no nixConfig: this flake has no binary cache of its own yet.
  # When one exists, two lines go here -- and in the consumers' own
  # nix.settings, since an input's nixConfig is only honoured with
  # accept-flake-config.

  # Pinned to the branch consumers run, not unstable, so dependency hashes
  # (pnpmDeps) match consumers (see README.md).
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    {
      self,
      nixpkgs,
      ...
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = lib.genAttrs systems;

      # Every `pkgs/<xy>/<name>/package.nix` (or `pkgs/<xy>/<name>.nix`) becomes
      # the package `<name>`; no index file to keep in sync. Same convention as
      # nixpkgs' pkgs/by-name, so a package can be moved upstream by `git mv`.
      # Anything else under pkgs/ (a helper next to a package, a per-package
      # default.nix) is not a package and is ignored rather than silently
      # becoming an attribute. The suffix test runs on the string component, not
      # the path: string functions on a path value copy that file to the store.
      packageFiles = builtins.filter (
        file:
        let
          parts = lib.path.subpath.components (lib.path.removePrefix ./pkgs file);
        in
        lib.hasSuffix ".nix" (lib.last parts)
        && (lib.length parts == 2 || (lib.length parts == 3 && lib.last parts == "package.nix"))
      ) (lib.filesystem.listFilesRecursive ./pkgs);

      nameOf =
        file:
        let
          parts = lib.path.subpath.components (lib.path.removePrefix ./pkgs file);
        in
        # Decided by depth, not by basename: a flat file may legitimately be
        # called `package.nix`, in which case it is the package `package`.
        if lib.length parts == 3 then
          lib.last (lib.init parts)
        else
          lib.removeSuffix ".nix" (lib.last parts);

      packageNames = map nameOf packageFiles;

      # Two files that reduce to the same name would otherwise disappear into
      # each other: listToAttrs keeps the first one and says nothing.
      duplicates = lib.unique (
        lib.filter (name: lib.count (other: other == name) packageNames > 1) packageNames
      );

      packagesFor =
        pkgs:
        if duplicates != [ ] then
          throw "estpkgs: two package files produce the same attribute name: ${lib.concatStringsSep ", " duplicates}"
        else
          lib.listToAttrs (
            map (file: lib.nameValuePair (nameOf file) (pkgs.callPackage file { })) packageFiles
          );

      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
          # GeoPulse is Business Source License 1.1 (Personal Use grant; converts
          # to AGPL-3.0 after 4 years), and Python `triangle` bundles Shewchuk's
          # non-commercial Triangle C library; nixpkgs classifies both as unfree.
          config.allowUnfreePredicate =
            pkg:
            lib.elem (lib.getName pkg) [
              "geopulse"
              "triangle"
            ];
        };

      # What this flake provides *and can build* on `system`, read back out of
      # the overlaid set so a sibling dependency would resolve from that same
      # set. The filter only hides platform mismatches: a package that fails to
      # evaluate fails here too, on every system, which is the point -- `nix
      # flake show` on Darwin must not report an empty set because something
      # broke. `nix build .#rybbit` on Darwin then says "does not provide
      # attribute" instead of a platform error from three phases deep.
      availableFor =
        system:
        let
          pkgs = pkgsFor system;
        in
        lib.filterAttrs (_: p: lib.meta.availableOn pkgs.stdenv.hostPlatform p) (
          lib.genAttrs packageNames (name: pkgs.${name})
        );

      # Beyond the packages themselves: each package's passthru.tests (as
      # `<name>-<test>`) and an updateScript that is a derivation (as
      # `<name>-update-script`), so a variant or updater that no longer builds
      # fails CI rather than a user's build or the next bumpkin run.
      extraChecksFor =
        name: p:
        lib.mapAttrs' (test: lib.nameValuePair "${name}-${test}") (p.passthru.tests or { })
        // lib.optionalAttrs (lib.isDerivation (p.passthru.updateScript or null)) {
          "${name}-update-script" = p.passthru.updateScript;
        };
    in
    {
      packages = forAllSystems availableFor;

      # Every package available on a given system, plus its extra checks, is
      # built by `nix flake check`. Read from self.packages so nixpkgs is
      # imported once per system for both outputs.
      checks = forAllSystems (
        system:
        let
          packages = self.packages.${system};
        in
        packages
        // lib.filterAttrs (_: lib.meta.availableOn (lib.systems.elaborate system)) (
          lib.concatMapAttrs extraChecksFor packages
        )
      );

      # Pure `final: prev:` -- no pinned nixpkgs, no extra arguments. Consumers
      # keep their own nixpkgs (26.11, 26.11-darwin) and just stack this on top.
      # Unfiltered: a consumer's own nixpkgs is the judge of what it can build.
      # Note: `openems` intentionally overrides nixpkgs' older Linux-only
      # `openems` (0.0.36) with headless v0.37.0 supporting Linux and macOS.
      overlays.default = final: _prev: packagesFor final;

      # Same formatter as the fleet configuration, so `nix fmt` means the same
      # thing in both repositories.
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
