# XPlasma on Nix

A flake that packages [XPlasma](https://tangled.org/hotsocket.fyi/xplasma)
(Windows XP visual styles, natively, on KDE Plasma) for NixOS, and exports a
**Home Manager module** and a **NixOS module** to install it declaratively.

The flake builds XPlasma from the project's own git repo (`trunk`, pinned by
`flake.lock`). It contains none of Microsoft's files: XPlasma takes what it
needs from your own Windows XP CD image, which you fetch after installing
(see [First run](#first-run)).

## What you get

- `xplasma` (CLI), `xplasma-edit` (XPlasma Properties), the Start-menu power
  chooser, the login helper service, and the desktop entries and `.themepack`
  MIME type.
- The Qt 6 **and** Qt 5 style plugins, the KWin window decoration, and the
  Wayland layer-shell plugin.
- XPlasma's patched builds of Plasma's own widgets (system tray,
  notifications, task manager, panel). Plasma 6.5 and newer compile these into
  their plugins, so XPlasma can't theme them without its own builds. The flake
  builds them for the Plasma series in **your** nixpkgs, from KDE's pinned
  sources.

## Requirements

- x86_64 Linux, with **KDE Plasma 6** (Wayland is what XPlasma is made for).
- Plasma 6.6, 6.7 or 6.8 (the series XPlasma has widget builds for). A newer
  Plasma uses the newest build that isn't newer than it. For anything older
  than 6.6 the widget builds are skipped.
- A first build compiles parts of `plasma-workspace` and `plasma-desktop`
  (a few minutes on a modern machine). It's cached afterwards.

## Using it with Home Manager

Add the flake as an input. `inputs.nixpkgs.follows` is optional, since the
modules build XPlasma against your own `pkgs` either way:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    xplasma = {
      url = "github:YOUR-NAME/xplasma-nix";   # wherever you host this flake
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, xplasma, ... }: {
    homeConfigurations.me = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        xplasma.homeManagerModules.default
        { programs.xplasma.enable = true; }
      ];
    };
  };
}
```

Home Manager as a NixOS module works the same way:

```nix
home-manager.users.me = {
  imports = [ xplasma.homeManagerModules.default ];
  programs.xplasma.enable = true;
};
```

### Options

| Option | Default | |
| --- | --- | --- |
| `programs.xplasma.enable` | `false` | Install XPlasma. |
| `programs.xplasma.package` | built from your `pkgs` | Override to use another build. |
| `programs.xplasma.autostart` | `true` | Link XPlasma's two login helpers (update check, text-scale service) into `~/.config/autostart`. |

## Using it as a NixOS module (all users)

```nix
{
  inputs.xplasma.url = "github:YOUR-NAME/xplasma-nix";

  outputs = { nixpkgs, xplasma, ... }: {
    nixosConfigurations.mybox = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        xplasma.nixosModules.default
        { programs.xplasma.enable = true; }
      ];
    };
  };
}
```

This installs the package system-wide and puts the login helpers in
`/etc/xdg/autostart`. It takes the same `package` and `autostart` options.

## Without modules

```nix
# overlay: adds pkgs.xplasma
nixpkgs.overlays = [ xplasma.overlays.default ];
environment.systemPackages = [ pkgs.xplasma ];
```

or try it without installing anything:

```console
$ nix run github:YOUR-NAME/xplasma-nix -- check
```

Flake outputs: `packages.x86_64-linux.{default,xplasma,xplasma-no-forks,forks,forktool}`,
`overlays.default`, `homeManagerModules.default`, `nixosModules.default`, and
`lib.mkPackages pkgs` (everything above, built for a given package set).

## First run

The module installs the program, but XPlasma keeps its state and the themes
in your home folder, and the XP files have to come from you. After
rebuilding and logging in to a Plasma session:

```console
$ xplasma check                           # can this desktop take the XP look?
$ xplasma setup --download-media          # fetch Windows XP from the Internet Archive
                                          # (or: --media /path/to/XP.iso)
$ xplasma list                            # the styles and themes it found
$ xplasma apply ~/.local/share/xplasma/Windows/Themes/Luna/Luna.theme
```

Or open **XPlasma Properties** (`xplasma-edit`) from the application menu and
pick a look there. Then **log out and back in** so Plasma loads the widgets.
`xplasma reset` returns to Plasma's own look.

`apply` copies the style plugins into `~/.local/lib/qt{5,6}/plugins` and
writes `~/.config/plasma-workspace/env/xplasma-style.sh` to point
`QT_PLUGIN_PATH` there; that is how XPlasma works on any distribution. (The flake's
build has been checked to compile and link, and the modules to evaluate; the
look itself hasn't been tested in a live Plasma session.) Since these are copies, run `xplasma apply` again
after upgrading XPlasma or Plasma (a check at login also swaps the widget
build when Plasma moves to another series).

## Updating

```console
$ nix flake update xplasma      # the XPlasma source, or nix flake update for everything
```

XPlasma's own in-app update check (the "XP update globe") will tell you about
new releases but can't install them: on NixOS the update is this flake update.

## Troubleshooting

- **`xplasma apply` says none of XPlasma's builds loads in Plasma X.Y.Z.**
  The widget builds are matched to your nixpkgs' Plasma. Make sure the
  module's `package` wasn't overridden with one built from a different
  nixpkgs, and that `xplasma check` runs inside the Plasma session.
- **Evaluation fails with `no widget forks for Plasma …`.** Pass
  `package = xplasma.packages.x86_64-linux.xplasma-no-forks;`; this is only
  right for Plasma 6.4 and older.
- **The flake can't fetch the source.** Tangled redirects its git URLs, and
  Nix needs the branch named: the input is
  `git+https://tangled.org/hotsocket.fyi/xplasma?ref=trunk`.
- **Building this flake straight from a checkout:** `git add` new files
  first; flakes only see tracked files.

## Layout

| | |
| --- | --- |
| `flake.nix` | Inputs, outputs, and the pick of widget builds for your Plasma. |
| `nix/package.nix` | The app, both styles, decoration and layer-shell plugin. |
| `nix/forks.nix` | The Plasma widget builds (from `src/app/overrides/forks.json`). |
| `nix/forktool.nix` | XPlasma's source patcher, used by `forks.nix`. |
| `nix/home-manager.nix`, `nix/nixos.nix` | The modules. |

XPlasma is GPL-3.0-or-later, by its authors. This flake only packages it.
