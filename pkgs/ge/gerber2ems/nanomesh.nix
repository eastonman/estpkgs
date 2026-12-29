# nanomesh -- 2D/3D mesh generation from image data (dependency of gerber2ems).
#
# Strips the optional Jupyter-only `itkwidgets` dependency (not in nixpkgs),
# which is only imported lazily by `Volume.show`.
{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  setuptools,
  ipython,
  ipywidgets,
  matplotlib,
  meshio,
  numpy,
  pyvista,
  scikit-image,
  scikit-learn,
  scipy,
  triangle,
}:

buildPythonPackage (finalAttrs: {
  pname = "nanomesh";
  version = "0.9.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "hpgem";
    repo = "nanomesh";
    tag = finalAttrs.version;
    hash = "sha256-rEH4DtIb9PXunNPvG1KOGEMWIs8L0Z4KKmoTX/GHkRk=";
  };

  patches = [ ./nanomesh-dedup-vertices.patch ];

  build-system = [ setuptools ];

  pythonRemoveDeps = [ "itkwidgets" ];

  dependencies = [
    ipython
    ipywidgets
    matplotlib
    meshio
    numpy
    pyvista
    scikit-image
    scikit-learn
    scipy
    triangle
  ];

  env.MPLBACKEND = "Agg";

  pythonImportsCheck = [ "nanomesh" ];

  postInstall = ''
    install -Dm644 "$src/LICENSE" "$out/share/doc/nanomesh/LICENSE"
  '';

  meta = {
    description = "Workflow tool for generating 2D and 3D meshes from image data";
    homepage = "https://github.com/hpgem/nanomesh";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
})
