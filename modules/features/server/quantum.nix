{
  self,
  root,
  ...
}: {
  # https://filebrowserquantum.com/en/docs/configuration/
  flake = {
    nixosModules = {
      quantum = {
        imports = with self.nixosModules; [
          quantumBase
          quantumNginx
          quantumBorg
          quantumAuthelia
        ];
      };

      quantumBase = {
        lib,
        pkgs,
        config,
        ...
      }: {
        imports = with self.nixosModules; [quantumOverlay];

        options = {
        };

        config = let
          cfg = config.features.quantum;
        in {};
      };

      quantumNginx = {
      };

      quantumBorg = {
      };

      quantumAuthelia = {
      };

      quantumOverlay = {
        lib,
        pkgs,
        config,
        ...
      }: let
        format = pkgs.formats.yaml {};
      in {
        options = {
          services = {
            quantum = {
              enable = lib.mkEnableOption "Quantum";

              package = lib.mkPackageOption pkgs "filebrowser-quantum" {};

              user = lib.mkOption {
                type = lib.types.str;
                default = "quantum";
                description = "User account under which Quantum runs.";
              };

              group = lib.mkOption {
                type = lib.types.str;
                default = "quantum";
                description = "Group under which Quantum runs.";
              };

              settings = lib.mkOption {
                default = {};
                description = ''
                  Settings for Quantum.
                  Refer to <https://filebrowserquantum.com/en/docs/configuration/> for all supported values.
                '';
                type = lib.types.submodule {
                  freeformType = format.type;

                  options = {
                    address = lib.mkOption {
                      default = "127.0.0.1";
                      description = ''
                        The address to listen on.
                      '';
                      type = lib.types.str;
                    };

                    port = lib.mkOption {
                      default = 8080;
                      description = ''
                        The port to listen on.
                      '';
                      type = lib.types.port;
                    };

                    root = lib.mkOption {
                      default = "/var/lib/quantum/data";
                      description = ''
                        The directory where Quantum stores files.
                      '';
                      type = lib.types.path;
                    };

                    database = lib.mkOption {
                      default = "/var/lib/quantum/db.sqlite3";
                      description = ''
                        The path to Quantum's sqlite database.
                      '';
                      type = lib.types.path;
                    };

                    cache-dir = lib.mkOption {
                      default = "/var/cache/quantum";
                      description = ''
                        The directory where Quantum stores its cache.
                      '';
                      type = lib.types.path;
                      readOnly = true;
                    };
                  };
                };
              };
            };
          };
        };

        config = let
          cfg = config.service.quantum;
        in
          lib.mkIf cfg.enable {
            systemd = {
              services.quantum = {
                after = ["network.target"];
                description = "Quantum";
                wantedBy = ["multi-user.target"];

                environment = {
                  FILEBROWSER_CONFIG = pkgs.formats.yaml.generate format cfg.settings;
                };

                serviceConfig = {
                  ExecStart = [
                    (lib.getExe cfg.package)
                  ];

                  StateDirectory = "quantum";
                  CacheDirectory = "quantum";
                  WorkingDirectory = cfg.settings.root;

                  User = cfg.user;
                  Group = cfg.group;
                  UMask = "0077";

                  NoNewPrivileges = true;
                  PrivateDevices = true;
                  ProtectKernelTunables = true;
                  ProtectKernelModules = true;
                  ProtectControlGroups = true;
                  MemoryDenyWriteExecute = true;
                  LockPersonality = true;
                  RestrictAddressFamilies = [
                    "AF_UNIX"
                    "AF_INET"
                    "AF_INET6"
                  ];
                  DevicePolicy = "closed";
                  RestrictNamespaces = true;
                  RestrictRealtime = true;
                  RestrictSUIDSGID = true;
                };
              };

              tmpfiles.settings.quantum = {
                "${cfg.settings.root}".d = {
                  inherit (cfg) user group;
                  mode = "0700";
                };

                "${cfg.settings.cache-dir}".d = {
                  inherit (cfg) user group;
                  mode = "0700";
                };

                "${dirOf cfg.settings.database}".d = {
                  inherit (cfg) user group;
                  mode = "0700";
                };
              };
            };

            users.users = lib.mkIf (cfg.user == "quantum") {
              quantum = {
                inherit (cfg) group;
                isSystemUser = true;
              };
            };

            users.groups = lib.mkIf (cfg.group == "quantum") {
              filebrowser = {};
            };
          };
      };
    };
  };
}
