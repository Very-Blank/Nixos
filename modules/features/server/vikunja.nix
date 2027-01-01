{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      vikunja = {
        imports = with self.nixosModules; [
          vikunjaBase
          vikunjaNginx
          vikunjaBorgbackup
          vikunjaAuthelia
          vikunjaPersistent
        ];
      };

      vikunjaBase = {
        lib,
        config,
        ...
      }: {
        options = {
          features = {
            vikunja = {
              domain = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "kanban";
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

          services = {
            vikunja = {
              user = lib.mkOption {
                type = lib.types.str;
                default = "vikunja";
                description = "User account under which Vikunja runs.";
              };

              group = lib.mkOption {
                type = lib.types.str;
                default = "vikunja";
                description = "Group under which Vikunja runs.";
              };
            };
          };
        };

        config = let
          cfg = config.features.vikunja;
        in {
          services = {
            vikunja = {
              enable = true;

              frontendScheme = "https";
              frontendHostname = "${cfg.domain}";
              address = "127.0.0.1";
              database = {
                type = "sqlite";
                path = "/var/lib/vikunja/vikunja.sqlite3";
              };

              settings = {
                service = {
                  enableregistration = false;

                  enableemailreminders = false;

                  enablelinksharing = false;
                  enablepublicteams = false;
                  enablecaldav = false;
                };

                sentry = {
                  enabled = false;
                  frontendenabled = false;
                };

                backgrounds = {
                  providers = {
                    unsplash = {
                      enabled = false;
                    };
                  };
                };

                defaultsettings = {
                  avatar_provider = "initials";
                  discoverable_by_name = false;
                  discoverable_by_email = false;
                  email_reminders_enabled = false;
                };
              };
            };
          };

          users = {
            users = {
              vikunja = {
                isSystemUser = true;
                group = "vikunja";
              };
            };

            groups.vikunja = {};
          };

          systemd = {
            services = {
              vikunja = {
                serviceConfig = {
                  DynamicUser = lib.mkForce false;
                  User = config.services.vikunja.user;
                  Group = config.services.vikunja.group;
                  UMask = "0077";

                  StateDirectoryMode = "0700";

                  NoNewPrivileges = true;
                  PrivateDevices = true;
                  DevicePolicy = "closed";
                  ProtectKernelTunables = true;
                  ProtectKernelModules = true;
                  ProtectKernelLogs = true;
                  ProtectControlGroups = true;
                  ProtectClock = true;
                  ProtectHostname = true;
                  MemoryDenyWriteExecute = true;
                  LockPersonality = true;
                  RestrictAddressFamilies = [
                    "AF_UNIX"
                    "AF_INET"
                    "AF_INET6"
                  ];
                  RestrictNamespaces = true;
                  RestrictRealtime = true;
                  RestrictSUIDSGID = true;
                  RemoveIPC = true;

                  ProtectSystem = "strict";
                  ProtectHome = true;
                  PrivateTmp = true;
                  ProtectProc = "invisible";
                  ProcSubset = "pid";
                  CapabilityBoundingSet = "";
                  AmbientCapabilities = "";
                  SystemCallArchitectures = "native";
                  SystemCallFilter = ["@system-service" "~@privileged"];
                };
              };
            };
          };
        };
      };

      vikunjaNginx = {config, ...}: let
        cfg = config.features.vikunja;
      in {
        services = {
          nginx = {
            virtualHosts."${cfg.domain}" = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;

              extraConfig = ''
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
                # add_header X-Content-Type-Options "nosniff" always;
                # add_header X-Frame-Options "SAMEORIGIN" always;
                # add_header Referrer-Policy "strict-origin-when-cross-origin" always;
                # add_header Content-Security-Policy "frame-ancestors 'self';" always;
              '';

              locations = {
                "/" = {
                  proxyPass = "http://${config.services.vikunja.address}:${toString config.services.vikunja.port}";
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
                    client_body_buffer_size 20m;
                    proxy_next_upstream error timeout invalid_header http_500 http_502 http_503; ## Timeout if the real server is dead.
                    proxy_redirect  http://  $scheme://;
                    # proxyWebsockets sets this:
                    # proxy_http_version 1.1;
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

      vikunjaBorgbackup = {
        warnings = [
          "Vikunja doesn't have it's borgbackup module implemented."
        ];
      };

      vikunjaAuthelia = {config, ...}: let
        cfg = config.features.vikunja;
        clientId = "vikunja-client";
      in {
        sops = {
          secrets = {
            "services/authelia/oidc_vikunja_secret" = {
              sopsFile = root + /secrets/services/authelia.yaml;

              owner = config.services.authelia.instances.main.user;
              group = config.services.authelia.instances.main.group;
              mode = "0400";

              restartUnits = ["authelia-main.service"];
            };

            "services/vikunja/client_secret" = {
              sopsFile = root + /secrets/services/vikunja.yaml;

              owner = config.services.vikunja.user;
              group = config.services.vikunja.group;
              mode = "0400";

              restartUnits = ["vikunja.service"];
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
                          client_secret = "{{ secret \"${config.sops.secrets."services/authelia/oidc_vikunja_secret".path}\" }}";

                          client_name = "Vikunja";
                          public = false;
                          authorization_policy = "two_factor";
                          require_pkce = false;
                          pkce_challenge_method = "";
                          redirect_uris = [
                            "https://${cfg.domain}/auth/openid/authelia"
                          ];
                          scopes = ["openid" "profile" "email"];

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

          vikunja = {
            settings = {
              auth = {
                local = {
                  enabled = false;
                };

                openid = {
                  enabled = true;
                  providers = {
                    authelia = {
                      name = "Login using authelia";
                      clientid = clientId;
                      clientsecret.file = config.sops.secrets."services/vikunja/client_secret".path;
                      authurl = "https://${config.features.authelia.domain}";
                      scope = "openid email profile";
                      logouturl = "https://${config.features.authelia.domain}/logout";
                    };
                  };
                };
              };
            };
          };

          systemd = {
            services = {
              vikunja = {
                after = ["authelia-main.service"];
              };
            };
          };
        };
      };

      vikunjaPersistent = {config, ...}: {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/vikunja";
                user = config.services.vikunja.user;
                group = config.services.vikunja.group;
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
