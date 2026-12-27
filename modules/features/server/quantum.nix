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

              environmentFile = lib.mkOption {
                type = with lib.types;
                  coercedTo (pathWith {
                    inStore = false;
                    absolute = true;
                  })
                  lib.singleton (listOf (pathWith {
                    inStore = false;
                    absolute = true;
                  }));
                default = [];
                example = "/var/lib/quantum.env";
                description = ''
                  Additional environment file or files as defined in {manpage}`systemd.exec(5)`.
                  Note that this file needs to be available on the host on which `quantum` is running.
                  ```
                '';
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
                    http = {
                      listen = lib.mkOption {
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
                    };

                    server = {
                      database = {
                        path = lib.mkOption {
                          default = "/var/lib/quantum/db.sqlite3";
                          description = ''
                            The path to Quantum's sqlite database.
                          '';
                          type = lib.types.pathWith {
                            inStore = false;
                            absolute = true;
                          };
                        };
                      };

                      cacheDir = lib.mkOption {
                        default = "/var/cache/quantum";
                        description = ''
                          The directory where Quantum stores its cache.
                        '';
                        type = lib.types.pathWith {
                          inStore = false;
                          absolute = true;
                        };
                        readOnly = true;
                      };

                      sources = lib.mkOption {
                        default = [
                          {
                            path = "/data";
                            config = {
                              defaultEnabled = true;
                            };
                          }
                        ];
                        description = ''
                          Storage sources exposed by Quantum.
                        '';
                        type = lib.types.listOf (
                          lib.types.submodule {
                            freeformType = format.type;

                            options = {
                              path = lib.mkOption {
                                description = ''
                                  The filesystem path to the source directory.
                                '';
                                type = lib.types.pathWith {
                                  inStore = false;
                                  absolute = true;
                                };
                              };

                              config = {
                                defaultEnabled = lib.mkOption {
                                  default = false;
                                  description = ''
                                    Whether this source is enabled by default for users.
                                  '';
                                  type = lib.types.bool;
                                };
                              };
                            };
                          }
                        );
                      };
                    };
                  };
                };
              };
            };
          };
        };

        config = let
          cfg = config.services.quantum;
        in
          lib.mkIf cfg.enable {
            systemd = {
              services.quantum = {
                after = ["network.target"];
                description = "Quantum";
                wantedBy = ["multi-user.target"];

                environment = {
                  FILEBROWSER_CONFIG = format.generate "config.yaml" cfg.settings;
                };

                serviceConfig = {
                  ExecStart = lib.getExe cfg.package;

                  Restart = "on-failure";
                  RestartSec = "5s";

                  StateDirectory = "quantum";
                  StateDirectoryMode = "0700";

                  CacheDirectory = "quantum";
                  CacheDirectoryMode = "0700";

                  WorkingDirectory = "/var/lib/quantum";

                  EnvironmentFile = cfg.environmentFile;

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

              tmpfiles = {
                settings = {
                  quantum = {
                    "/var/lib/quantum".d = {
                      inherit (cfg) user group;
                      mode = "0700";
                    };

                    "${cfg.settings.server.cacheDir}".d = {
                      inherit (cfg) user group;
                      mode = "0700";
                    };

                    "${dirOf cfg.settings.server.database.path}".d =
                      lib.optionalAttrs (dirOf cfg.settings.server.database.path != "/var/lib/quantum")
                      {
                        inherit (cfg) user group;
                        mode = "0700";
                      };
                  };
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
              quantum = {};
            };
          };
      };
    };
  };
}
