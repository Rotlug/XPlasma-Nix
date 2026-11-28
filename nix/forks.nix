{
  lib,
  runCommand,
  patchelf,
  fetchurl,
  xz,
  kdePackages,
  forktool,
  src,
  # The Plasma series to build for: a key of overrides/forks.json ("6.8").
  series,
}:

# XPlasma's builds of Plasma's own widgets (system tray, notifications, task
# manager, panel). Plasma 6.5+ compiles these into its plugins, where a copy
# in the home folder can't replace them, so XPlasma ships patched builds,
# one per Plasma series (see the project's build-forks.sh, which this mirrors).
#
# Result: $out/<series>/plasma/applets/<id>.so
let
  forks = builtins.fromJSON (builtins.readFile "${src}/src/app/overrides/forks.json");
  spec =
    forks.${series}
      or (throw "XPlasma has no widget forks for Plasma ${series}; it supports: ${lib.concatStringsSep ", " (lib.attrNames forks)}");

  tarballs = lib.mapAttrs (
    project: s:
    fetchurl {
      # (KDE's betas, x.y.90 and up, are under unstable/.)
      url = "mirror://kde/${
        if lib.hasInfix ".9" (lib.removePrefix (lib.versions.majorMinor s.version) s.version) then
          "unstable"
        else
          "stable"
      }/plasma/${s.version}/${project}-${s.version}.tar.xz";
      sha256 = s.sha256;
    }
  ) spec.sources;

  # Plasma's pristine sources, patched by the project's own tool.
  patched =
    runCommand "xplasma-forks-source-${series}"
      {
        nativeBuildInputs = [
          xz
          forktool
        ];
      }
      ''
        mkdir pristine
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (p: t: "tar xJf ${t} -C pristine") tarballs
        )}
        xplasma-forktool fork-sources ${series} pristine $out
      '';

  targetsOf = project: map (w: w.id) (lib.filter (w: w.project == project) spec.widgets);

  # The nixpkgs build of each project, rebuilt from the patched source for
  # XPlasma's targets only.
  build =
    project:
    let
      version = spec.sources.${project}.version;
    in
    kdePackages.${project}.overrideAttrs (old: {
      pname = "xplasma-fork-${project}";
      inherit version;
      src = "${patched}/${project}-${version}";
      # nixpkgs' patches are for its own (newer) source of this project.
      patches = [ ];
      postPatch = "";
      outputs = [ "out" ];
      separateDebugInfo = false;
      doCheck = false;
      cmakeFlags = (old.cmakeFlags or [ ]) ++ [
        "-DBUILD_TESTING=OFF"
        "-DBUILD_KCM_TABLET=OFF"
      ];
      dontWrapQtApps = true;
      nativeBuildInputs = old.nativeBuildInputs ++ [ patchelf ];
      buildPhase = ''
        runHook preBuild
        cmake --build . --parallel $NIX_BUILD_CORES --target ${lib.concatStringsSep " " (targetsOf project)}
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p $out/plasma/applets
        ${lib.concatMapStringsSep "\n" (t: "cp -p bin/plasma/applets/${t}.so $out/plasma/applets/") (
          targetsOf project
        )}
        # The plugins link libraries built beside them (libtaskmanager and
        # friends); they must load the installed Plasma's copies instead, as
        # they do in a normal install.
        for so in $out/plasma/applets/*.so; do
          kept=$(patchelf --print-rpath "$so" | tr ':' '\n' | grep -v '^/build' | paste -sd: - || true)
          patchelf --set-rpath "$kept:${
            lib.makeLibraryPath [
              kdePackages.plasma-workspace
              kdePackages.plasma-desktop
            ]
          }" "$so"
        done
        runHook postInstall
      '';
      postInstall = "";
      postFixup = "";
      preFixup = "";
    });

  projects = lib.unique (map (w: w.project) spec.widgets);
in
runCommand "xplasma-forks-${series}" { } ''
  mkdir -p $out/${series}/plasma/applets
  ${lib.concatMapStringsSep "\n" (p: "cp -p ${build p}/plasma/applets/*.so $out/${series}/plasma/applets/") projects}
''
