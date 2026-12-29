# casefy -- string case conversion utilities (dependency of pyserde).
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
}:

buildPythonPackage (finalAttrs: {
  pname = "casefy";
  version = "1.1.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "dmlls";
    repo = "python-casefy";
    tag = "v${finalAttrs.version}";
    hash = "sha256-fXwxVviszgC3QMwbgcw/CXa1xkL1zyozsmKi2OAEwg8=";
  };

  build-system = [ hatchling ];

  checkPhase = ''
    runHook preCheck
    python tests/test_casefy.py
    runHook postCheck
  '';

  pythonImportsCheck = [ "casefy" ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/casefy/LICENSE"
  '';

  meta = {
    description = "Utilities for string case conversion";
    homepage = "https://github.com/dmlls/python-casefy";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
