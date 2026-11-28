self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.xplasma;
in
{
  options.programs.xplasma = {
    enable = lib.mkEnableOption "XPlasma, Windows XP visual styles on KDE Plasma";

    package = lib.mkOption {
      type = lib.types.package;
      default = (self.lib.mkPackages pkgs).xplasma;
      defaultText = lib.literalExpression "(xplasma.lib.mkPackages pkgs).xplasma";
      description = ''
        The XPlasma package, built against this system's `pkgs` so that its
        builds of Plasma's widgets match the Plasma you run.
      '';
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start XPlasma's login helpers for every user (the update check, and the text-scale service).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    # XDG autostart, system-wide (users' own ~/.config/autostart wins).
    environment.etc = lib.mkIf cfg.autostart {
      "xdg/autostart/fyi.hotsocket.xplasma.updates.desktop".source =
        "${cfg.package}/share/xplasma/autostart/fyi.hotsocket.xplasma.updates.desktop";
      "xdg/autostart/fyi.hotsocket.xplasma.text.desktop".source =
        "${cfg.package}/share/xplasma/autostart/fyi.hotsocket.xplasma.text.desktop";
    };
  };
}
