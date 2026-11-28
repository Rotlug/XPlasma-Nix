{
  description = "XPlasma: Windows XP visual styles, natively, on KDE Plasma";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The project's own git repo ("trunk" is its default branch).
    xplasma-src = {
      url = "git+https://tangled.org/hotsocket.fyi/xplasma?ref=trunk";
      flake = false;
    };
  };

  outputs =
    { self, nixpkgs, xplasma-src, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" ];
      forAll = f: lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});

      # Release number, as in the project's project.ini.
      version = lib.head (lib.match ".*\nVersion=([0-9]+)\n.*" (builtins.readFile "${xplasma-src}/project.ini"));

      # Everything XPlasma builds, for a given package set. The widget forks
      # must match the Plasma in *that* package set, so the modules call this
      # with the user's own `pkgs`, not this flake's.
      mkPackages =
        pkgs:
        let
          forktool = pkgs.callPackage ./nix/forktool.nix { src = xplasma-src; inherit version; };

          # Plasma series XPlasma has widget forks for (overrides/forks.json).
          supported = lib.attrNames (builtins.fromJSON (builtins.readFile "${xplasma-src}/src/app/overrides/forks.json"));
          plasma = lib.versions.majorMinor pkgs.kdePackages.plasma-workspace.version;
          # The newest supported series that isn't newer than this Plasma
          # (XPlasma itself falls back the same way at run time).
          usable = lib.filter (s: lib.versionAtLeast plasma s) supported;
          series = lib.last (lib.sort lib.versionOlder usable);

          mkForks = series: pkgs.callPackage ./nix/forks.nix { src = xplasma-src; inherit forktool series; };
          mkXplasma = forks: pkgs.callPackage ./nix/package.nix { src = xplasma-src; inherit version forks; };
        in
        rec {
          inherit forktool;
          # Plasma's widgets patched for this Plasma (null if older than any
          # supported series: Plasma 6.4 and older take XPlasma's QML directly).
          forks = if usable == [ ] then null else mkForks series;
          xplasma = mkXplasma forks;
          # Without the widget forks (skips a long build): only for Plasma 6.4 and older.
          xplasma-no-forks = mkXplasma null;
          default = xplasma;
        };
    in
    {
      lib.mkPackages = mkPackages;

      packages = forAll mkPackages;

      overlays.default = final: _prev: { xplasma = (mkPackages final).xplasma; };

      homeManagerModules.default = import ./nix/home-manager.nix self;
      homeManagerModules.xplasma = self.homeManagerModules.default;

      nixosModules.default = import ./nix/nixos.nix self;
      nixosModules.xplasma = self.nixosModules.default;
    };
}
