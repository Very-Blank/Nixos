{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      quantum = {
        imports = with self.nixosModules; [
          quantumBase
          quantumNginx
          quantumBorg
          quantumPersistent
          quantumAuthelia
        ];
      };

      quantumBase = {
        lib,
        config,
        ...
      }: {
        imports = with self.nixosModules; [quantumOverlay];

        options = {
          features = {
            quantum = {
              domain = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "files";
                    };
                  };
                };

                apply = domain:
                  domain
                  // {
                    __toString = self: "${self.child}.${self.base}";
                  };
              };
            };
          };
        };

        config = let
          cfg = config.features.quantum;
        in {
          sops = {
            secrets = {
              "services/quantum/env" = {
                sopsFile = root + /secrets/services/quantum.yaml;
                restartUnits = ["quantum.service"];
              };
            };
          };

          services = {
            quantum = {
              enable = true;
              environmentFile = config.sops.secrets."services/quantum/env".path;
              settings = {
                http = {
                  trustProxyHeaders = true;
                  externalUrl = "https://${cfg.domain}";
                };
              };
            };
          };
        };
      };

      quantumNginx = {config, ...}: let
        cfg = config.features.quantum;
      in {
        services = {
          nginx = {
            virtualHosts."${cfg.domain}" = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;

              extraConfig = ''
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
                add_header X-Content-Type-Options "nosniff" always;
                add_header X-Frame-Options "SAMEORIGIN" always;
                add_header Referrer-Policy "strict-origin-when-cross-origin" always;
                add_header Content-Security-Policy "frame-ancestors 'self';" always;
              '';

              locations = {
                "/" = {
                  proxyPass = "http://${config.services.quantum.settings.http.listen}:${toString config.services.quantum.settings.http.port}";
                  proxyWebsockets = true;
                  extraConfig = ''
                    ## Headers
                    proxy_set_header Host $host;
                    proxy_set_header X-Original-URL $scheme://$host$request_uri;
                    proxy_set_header X-Forwarded-Proto $scheme;
                    proxy_set_header X-Forwarded-Host $host;
                    proxy_set_header X-Forwarded-URI $request_uri;
                    proxy_set_header X-Forwarded-Ssl on;
                    proxy_set_header X-Forwarded-For $remote_addr;
                    proxy_set_header X-Real-IP $remote_addr;

                    ## Basic Proxy Configuration
                    client_body_buffer_size 128k;
                    proxy_next_upstream error timeout invalid_header http_500 http_502 http_503; ## Timeout if the real server is dead.
                    proxy_redirect  http://  $scheme://;
                    # This is set by proxyWebSockets.
                    #proxy_http_version 1.1;
                    proxy_buffers 64 256k;

                    ## Advanced Proxy Configuration
                    send_timeout 5m;
                    proxy_read_timeout 360;
                    proxy_send_timeout 360;
                    proxy_connect_timeout 360;
                  '';
                };
              };
            };
          };
        };
      };

      quantumBorg = {
        warnings = [
          "Quantum doesn't have it's borgbackup module implemented."
        ];
      };

      quantumPersistent = {config, ...}: {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/quantum";
                user = config.services.quantum.user;
                group = config.services.quantum.group;
                mode = "0700";
              }
            ];
          };
        };
      };

      quantumAuthelia = {config, ...}: let
        cfg = config.features.quantum;
        clientId = "filebrowser-quantum-client";
      in {
        sops = {
          secrets = {
            "services/authelia/oidc_quantum_secret" = {
              sopsFile = root + /secrets/services/authelia.yaml;
              owner = config.services.authelia.instances.main.user;
              group = config.services.authelia.instances.main.group;
              mode = "0400";
              restartUnits = ["authelia-main.service"];
            };
          };
        };

        services = {
          authelia = {
            instances = {
              main = {
                environmentVariables = {
                  X_AUTHELIA_CONFIG_FILTERS = "template";
                };

                settings = {
                  identity_providers = {
                    oidc = {
                      clients = [
                        {
                          client_id = clientId;
                          client_secret = "{{ secret \"${config.sops.secrets."services/authelia/oidc_quantum_secret".path}\" }}";

                          client_name = "FileBrowser Quantum";
                          public = false;
                          authorization_policy = "two_factor";
                          require_pkce = false;
                          pkce_challenge_method = "";
                          redirect_uris = [
                            "https://${cfg.domain}/api/auth/oidc/callback"
                          ];
                          scopes = ["openid" "profile" "groups" "email"];

                          response_types = ["code"];
                          grant_types = ["authorization_code"];
                          access_token_signed_response_alg = "none";
                          userinfo_signed_response_alg = "none";
                          token_endpoint_auth_method = "client_secret_basic";
                        }
                      ];
                    };
                  };
                };
              };
            };
          };

          quantum = {
            settings = {
              auth = {
                methods = {
                  password = {
                    enabled = false;
                  };

                  oidc = {
                    enabled = true;
                    inherit clientId;
                    clientSecret = "\${FILEBROWSER_OIDC_CLIENT_SECRET}"; # From secrets/services/quantum.yaml
                    issuerUrl = "https://${config.features.authelia.domain}";
                    scopes = "openid email profile groups";
                    userIdentifier = "preferred_username";
                    adminGroup = "admin";
                    logoutRedirectUrl = "https://${config.features.authelia.domain}/logout";
                  };
                };
              };
            };
          };
        };
      };

      # For some reason the nixpkgs would rather have an unsafe version of file-browser than quantum.
      # Please don't use file-browser and definitely don't expose it to the internet.
      # <https://hacdias.com/2026/07/28/filebrowser/>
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

                  ProtectSystem = "strict";
                  ReadWritePaths =
                    map (s: "-${s.path}") cfg.settings.server.sources
                    ++ lib.optional (dirOf cfg.settings.server.database.path != "/var/lib/quantum")
                    (dirOf cfg.settings.server.database.path);
                  ProtectHome = true; # drop if any source lives under /home
                  PrivateTmp = true;
                  ProtectProc = "invisible";
                  ProcSubset = "pid";
                  ProtectKernelLogs = true;
                  ProtectClock = true;
                  ProtectHostname = true;
                  CapabilityBoundingSet = "";
                  AmbientCapabilities = "";
                  SystemCallArchitectures = "native";
                  SystemCallFilter = ["@system-service" "~@privileged"];
                };
              };

              tmpfiles = {
                settings = {
                  quantum = lib.mkMerge [
                    {
                      "/var/lib/quantum".d = {
                        inherit (cfg) user group;
                        mode = "0700";
                      };

                      "${cfg.settings.server.cacheDir}".d = {
                        inherit (cfg) user group;
                        mode = "0700";
                      };
                    }

                    (lib.optionalAttrs
                      (dirOf cfg.settings.server.database.path != "/var/lib/quantum")
                      {
                        "${dirOf cfg.settings.server.database.path}".d = {
                          inherit (cfg) user group;
                          mode = "0700";
                        };
                      })
                  ];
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
