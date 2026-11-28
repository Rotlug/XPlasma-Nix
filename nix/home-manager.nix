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
        The XPlasma package. The default is built against the `pkgs` of your
        configuration, so that its builds of Plasma's widgets match the
        Plasma you run.
      '';
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Start XPlasma's login helpers (the update check, and the service that
        keeps XP's text sized to the display), as XPlasma's own installer sets
        up in `~/.config/autostart`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # bin/xplasma, bin/xplasma-edit (XPlasma Properties), the desktop entries
    # and the .themepack MIME type.
    home.packages = [ cfg.package ];

    xdg.configFile = lib.mkIf cfg.autostart {
      "autostart/fyi.hotsocket.xplasma.updates.desktop".source =
        "${cfg.package}/share/xplasma/autostart/fyi.hotsocket.xplasma.updates.desktop";
      "autostart/fyi.hotsocket.xplasma.text.desktop".source =
        "${cfg.package}/share/xplasma/autostart/fyi.hotsocket.xplasma.text.desktop";
    };
  };
}
