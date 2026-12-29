# pyserde -- serialization library on top of Python dataclasses.
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  hatch-vcs,
  typing-extensions,
  casefy,
  jinja2,
  plum-dispatch,
  beartype,
  pyyaml,
}:

buildPythonPackage (finalAttrs: {
  pname = "pyserde";
  version = "0.33.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "yukinarit";
    repo = "pyserde";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hUKhjOIQzMg9qDr2OzluYHt0REQuTpXivDsx0ZPRw3U=";
  };

  env.SETUPTOOLS_SCM_PRETEND_VERSION = finalAttrs.version;

  build-system = [
    hatchling
    hatch-vcs
  ];

  pythonRelaxDeps = [ "typing-extensions" ];

  dependencies = [
    typing-extensions
    casefy
    jinja2
    plum-dispatch
    beartype
  ];

  optional-dependencies = {
    yaml = [ pyyaml ];
  };

  pythonImportsCheck = [
    "serde"
    "serde.json"
  ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/pyserde/LICENSE"
  '';

  meta = {
    description = "Serialization library on top of Python dataclasses";
    homepage = "https://github.com/yukinarit/pyserde";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
