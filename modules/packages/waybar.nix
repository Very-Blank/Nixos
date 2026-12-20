{
  self,
  inputs,
  ...
}: {
  perSystem = {
    lib,
    pkgs,
    ...
  }: {
    packages.waybar = lib.makeOverridable (module: let
      cfg = self.lib.evalConfig pkgs self.configOptions.waybar module;

      config = (pkgs.formats.json {}).generate "config.json" (self.settings.waybar {
        inherit lib;
        inherit pkgs;
        inherit cfg;
      });

      style = pkgs.writeText "style.css" (self.css.waybar {
        palette = inputs.colors.lib.withHash self.globals.theme.palette;
        fontFamily = cfg.font.family;
        fontWeight = "normal";
      });

      fontsConf = pkgs.makeFontsConf {
        fontDirectories = [
          cfg.font.package
        ];
      };

      gsettings = let
        schemas = pkgs.gsettings-desktop-schemas;
        deps = [
          "org.gnome.desktop.enums.xml"
          "org.gnome.desktop.interface.gschema.xml"
        ];
      in
        pkgs.runCommand "waybar-gsettings"
        {
          gschema = ''
            [org.gnome.desktop.interface]
            icon-theme='${cfg.icons.theme}'
          '';

          passAsFile = ["gschema"];
          nativeBuildInputs = [
            pkgs.glib
          ];
        }
        ''
          mkdir -p $out/
          cp ${schemas}/share/gsettings-schemas/${schemas.name}/glib-2.0/schemas/{${lib.strings.concatStringsSep "," deps}} $out/
          cp $gschemaPath $out/waybar.gschema.override
          glib-compile-schemas --strict $out
        '';
    in pkgs.symlinkJoin {
      name = "waybar";
      paths = [pkgs.waybar];
      buildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/waybar \
          --add-flag --config --add-flag ${config} \
          --add-flag --style --add-flag ${style} \
          --set FONTCONFIG_FILE ${fontsConf} \
          --prefix XDG_DATA_DIRS : ${cfg.icons.package}/share \
          --set GSETTINGS_SCHEMA_DIR ${gsettings} \
          --set GSETTINGS_BACKEND memory
      '';

      meta = {
        mainProgram = "waybar";
      };
    }) {};
  };

  flake = {
    userModules.waybarService = user: {
      lib,
      pkgs,
      ...
    }: {
      core = {
        services = {
          ${user} = {
            waybar = {
              Unit = {
                Description = "Waybar service";
                PartOf = ["graphical-session.target"];
                After = ["graphical-session.target"];
              };

              Service = {
                Type = "exec";
                ExecStart = ["${lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.waybar}"];
                Restart = "on-failure";
                RestartSec = "1s";
                KillMode = "process";
              };

              Install.WantedBy = ["graphical-session.target"];
            };
          };
        };
      };
    };

    configOptions.waybar = {
      lib,
      pkgs,
      ...
    }: {
      options = {
        font = lib.mkOption {
          type = lib.types.submodule {
            options = {
              package = lib.mkOption {
                type = lib.types.package;
              };

              family = lib.mkOption {
                type = lib.types.nonEmptyStr;
              };
            };
          };

          default = {
            package = pkgs.nerd-fonts._0xproto;
            family = "0xProto Nerd Font";
          };
        };

        icons = lib.mkOption {
          type = lib.types.submodule {
            options = {
              package = lib.mkOption {
                type = lib.types.package;
              };

              theme = lib.mkOption {
                type = lib.types.nonEmptyStr;
              };
            };
          };

          default = {
            package = pkgs.papirus-icon-theme;
            theme = "Papirus";
          };
        };

        features = lib.mkOption {
          type = lib.types.listOf (lib.types.enum [
            "audio"
            "backlight"
            "system-info"
            "battery"
            "tray"
          ]);

          default = [
            "audio"
            "backlight"
            "system-info"
            "battery"
            "tray"
          ];
        };

        leftModules = lib.mkOption {
          type = lib.types.listOf lib.types.nonEmptyStr;
          default = ["niri/workspaces"];
        };
      };
    };

    settings.waybar = {
      lib,
      pkgs,
      cfg,
    }: let
      enabled = f: (builtins.elem f cfg.features);
    in
      {
        layer = "top";
        position = "top";
        margin = "5 10 5 10";
        height = 33;

        modules-center = ["clock"];

        modules-left =
          cfg.leftModules
          ++ [
            "keyboard-state"
            "custom/poweroff"
            "custom/hibernate"
            "custom/reboot"
          ];

        modules-right =
          (lib.optional (enabled "audio") "pulseaudio")
          ++ (lib.optional (enabled "backlight") "backlight")
          ++ (lib.optional (enabled "system-info") "memory")
          ++ (lib.optional (enabled "system-info") "cpu")
          ++ (lib.optional (enabled "battery") "battery")
          ++ (lib.optional (enabled "tray") "tray");

        "keyboard-state" = {
          capslock = true;
          format = "{icon}";
          format-icons = {
            locked = "";
            unlocked = "";
          };
        };

        "clock" = {
          format = "{:%a %d %b %I:%M %p}";
          tooltip = false;
        };

        "custom/poweroff" = {
          format = "";
          on-double-click = "poweroff";
          tooltip = false;
        };

        "custom/hibernate" = {
          format = "⭘";
          on-double-click = "systemctl hibernate";
          tooltip = false;
        };

        "custom/reboot" = {
          format = "";
          on-double-click = "reboot";
          tooltip = false;
        };
      }
      // (lib.optionalAttrs (enabled "audio") {
        "pulseaudio" = {
          reverse-scrolling = 1;
          format = "{volume}% {icon}  {format_source}";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = "{volume}% ";
          format-source-muted = "";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "${lib.getExe pkgs.pavucontrol}";
          min-length = 13;
          tooltip = false;
        };
      })
      // (lib.optionalAttrs (enabled "backlight") {
        "backlight" = {
          format = "{percent}% {icon}";
          format-icons = [
            "󰛩"
            "󱩎"
            "󱩏"
            "󱩐"
            "󱩑"
            "󱩒"
            "󱩓"
            "󱩔"
            "󱩕"
            "󱩖"
            "󰛨"
          ];
          min-length = 7;
          tooltip = false;
        };
      })
      // (lib.optionalAttrs (enabled "system-info") {
        "memory" = {
          interval = 30;
          format = "{}% ";
          tooltip = false;
        };

        "cpu" = {
          interval = 2;
          format = "{usage}% ";
          min-length = 6;
          tooltip = false;
        };
      })
      // (lib.optionalAttrs (enabled "battery") {
        "battery" = {
          interval = 2;
          states = {
            warning = 30;
            critical = 15;
          };
          format = "{capacity}% {icon}";
          format-charging = "{capacity}% 󰂄";
          format-plugged = "{capacity}% ";
          format-alt = "{time} {icon}";
          format-icons = [
            "󰁺"
            "󰁻"
            "󰁼"
            "󰁽"
            "󰁾"
            "󰁿"
            "󰂀"
            "󰂁"
            "󰂂"
            "󰁹"
          ];
          tooltip = false;
        };
      })
      // (lib.optionalAttrs (enabled "tray") {
        "tray" = {
          icon-size = 20;
          spacing = 10;
          tooltip = false;
        };
      });

    css.waybar = {
      palette,
      fontFamily,
      fontWeight,
    }: ''
      * {
          border: none;
          border-radius: 0;
          font-family: '${fontFamily}';
          font-weight: ${fontWeight};
          min-height: 20px;
      }

      window#waybar {
          background: transparent;
      }

      window#waybar.hidden {
          opacity: 0.2;
      }

      #workspaces {
          margin-right: 8px;
          border-radius: 10px;
          transition: none;
          background: ${palette.base00};
      }

      #workspaces button {
          padding: 5px;
          font-size: 18px;
          color: ${palette.base03};
          background: transparent;
          transition: none;
      }

      #workspaces button.persistent {
          color: ${palette.base04};
          font-size: 12px;
      }

      #workspaces button:hover {
          border-radius: inherit;
          color: ${palette.base00};
          background: ${palette.base03};
          box-shadow: inherit;
          text-shadow: inherit;
          transition: none;
      }

      #workspaces button.active {
          border-radius: inherit;
          color: ${palette.base06};
          background: ${palette.base01};
      }

      #keyboard-state,
      #clock,
      #pulseaudio,
      #cpu,
      #memory,
      #backlight,
      #battery,
      #tray {
          margin-right: 8px;
          padding-left: 16px;
          padding-right: 16px;
          border-radius: 10px;
          transition: none;
          color: ${palette.base06};
          background: ${palette.base00};
      }

      #custom-poweroff,
      #custom-hibernate,
      #custom-reboot {
          margin-right: 8px;
          padding-left: 14px;
          padding-right: 18px;
          border-radius: 10px;
          transition: none;
          color: ${palette.base06};
          background: ${palette.base00};
      }

      #pulseaudio.muted {
          background-color: ${palette.base0E};
          color: ${palette.base00};
      }

      #battery.charging {
          background-color: ${palette.base0B};
          color: ${palette.base00};
      }

      #battery.warning:not(.charging) {
          background-color: ${palette.base0A};
          color: ${palette.base00};
      }

      #battery.critical:not(.charging) {
          background-color: ${palette.base08};
          color: ${palette.base00};
          animation-name: blink;
          animation-duration: 0.5s;
          animation-timing-function: linear;
          animation-iteration-count: infinite;
          animation-direction: alternate;
      }

      @keyframes blink {
          to {
              background-color: ${palette.base06};
              color: ${palette.base00};
          }
      }
    '';
  };
}
