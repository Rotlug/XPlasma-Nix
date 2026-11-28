{ stdenv, cmake, ninja, pkg-config, zlib, xz, bzip2, kdePackages, src, version }:

# xplasma-forktool: the patcher that turns Plasma's pristine sources into
# XPlasma's forks of its widgets (needs Qt Core only).
stdenv.mkDerivation {
  pname = "xplasma-forktool";
  inherit version src;
  nativeBuildInputs = [ cmake ninja pkg-config ];
  buildInputs = [ zlib xz bzip2 kdePackages.qtbase kdePackages.qtdeclarative ];
  cmakeFlags = [ "-DQT_MAJOR=6" ];
  ninjaFlags = [ "xplasma-forktool" ];
  dontWrapQtApps = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 src/app/xplasma-forktool $out/bin/xplasma-forktool
    runHook postInstall
  '';
}
