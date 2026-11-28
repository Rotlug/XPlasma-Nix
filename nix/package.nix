{
  lib,
  stdenv,
  src,
  version,
  cmake,
  ninja,
  pkg-config,
  python3,
  zlib,
  xz,
  bzip2,
  kdePackages,
  libsForQt5,
  # Plasma's widget forks (nix/forks.nix), needed on Plasma 6.5 and newer.
  # null builds XPlasma without them.
  forks ? null,
}:

# XPlasma's native build (./build.sh native, without the Plasma widget forks):
# the Qt 6 app (CLI, editor, power chooser, service), the Qt 6 and Qt 5 style
# plugins, the KWin window decoration and the Wayland layer-shell plugin.
#
# Upstream builds the Qt 5 and Qt 6 halves as two CMake builds into one
# prefix. Nix's Qt wrapper hook refuses to see both Qts at once, so the Qt 5
# style plugin is its own derivation, joined into the final prefix.
let
  meta = {
    description = "Windows XP visual styles, natively, on KDE Plasma";
    homepage = "https://tangled.org/hotsocket.fyi/xplasma";
    license = lib.licenses.gpl3Plus;
    platforms = [ "x86_64-linux" ];
  };

  style-qt5 = stdenv.mkDerivation {
    pname = "xplasma-style-qt5";
    inherit version src meta;
    nativeBuildInputs = [ cmake ninja pkg-config ];
    buildInputs = [ libsForQt5.qtbase ];
    cmakeFlags = [ "-DQT_MAJOR=5" ];
    # Only the plugin is wanted; skip tools and tests that build with it.
    ninjaFlags = [ "xplasma" ];
    dontWrapQtApps = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 libxplasma.so $out/lib/xplasma/qt5/styles/libxplasma.so
      runHook postInstall
    '';
  };
in
stdenv.mkDerivation {
  pname = "xplasma";
  inherit version src;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    kdePackages.wrapQtAppsHook
    kdePackages.extra-cmake-modules
  ];

  buildInputs = [
    zlib
    xz
    bzip2
    kdePackages.qtbase
    kdePackages.qtdeclarative
    kdePackages.qtwayland
    kdePackages.kcoreaddons
    kdePackages.kdecoration
    kdePackages.layer-shell-qt
  ];

  cmakeFlags = [
    "-DQT_MAJOR=6"
  ];

  # `xplasma apply` looks for the style plugins beside bin/, in lib/xplasma.
  postInstall = ''
    mkdir -p $out/lib/xplasma/qt5
    cp -r ${style-qt5}/lib/xplasma/qt5/styles $out/lib/xplasma/qt5/

    # What install.sh does: desktop entries point at the installed programs.
    for f in $out/share/applications/*.desktop; do
      sed -i "s|^Exec=xplasma-|Exec=$out/bin/xplasma-|" "$f"
    done
    for f in $out/share/xplasma/autostart/*.desktop; do
      sed -i "s|^Exec=xplasma|Exec=$out/bin/xplasma|" "$f"
    done
  '' + lib.optionalString (forks != null) ''
    mkdir -p $out/lib/xplasma/forks
    cp -r --no-preserve=mode ${forks}/* $out/lib/xplasma/forks/
  '';

  passthru = { inherit style-qt5; };

  meta = meta // { mainProgram = "xplasma"; };
}
