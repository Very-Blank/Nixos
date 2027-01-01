{
  self,
  root,
  ...
}: {
  ## don't hardcode the name authelia-main get it from the config.
  flake = {
    nixosModules = {
      authelia = {
        imports = with self.nixosModules; [
          autheliaBase
          autheliaFail2ban
          autheliaNginx
          autheliaBorgbackup
          autheliaPersistent
        ];
      };

      autheliaBase = {
        lib,
        pkgs,
        config,
        ...
      }: {
        options = {
          features = {
            authelia = {
              domain = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "auth";
                    };
                  };
                };

                apply = domain:
                  domain
                  // {
                    __toString = self: "${self.child}.${self.base}";
                  };
              };

              smtp = {
                address = lib.mkOption {
                  type = lib.types.nonEmptyStr;
                };

                username = lib.mkOption {
                  type = lib.types.nonEmptyStr;
                };
              };

              secretsDir = lib.mkOption {
                type = lib.types.pathWith {
                  inStore = false;
                  absolute = true;
                };
                default = "/var/lib/authelia-secrets";
              };

              sessionName = lib.mkOption {
                type = lib.types.nonEmptyStr;
                default = "authelia_session";
              };
            };
          };
        };

        config = let
          cfg = config.features.authelia;
        in {
          sops = {
            secrets = {
              "services/authelia/storage_encryption_key" = {
                sopsFile = root + /secrets/services/authelia.yaml;
                restartUnits = ["authelia-main.service"];
              };

              "services/authelia/users_database" = {
                sopsFile = root + /secrets/services/authelia-users.yaml;
                format = "yaml";
                key = "";

                owner = config.services.authelia.instances.main.user;
                group = config.services.authelia.instances.main.group;
                mode = "0400";

                restartUnits = ["authelia-main.service"];
              };

              "services/authelia/smtp_password" = {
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
                  enable = true;

                  secrets = let
                    oidcUsed =
                      (config.services.authelia.instances.main.settings.identity_providers.oidc.clients or []) != [];
                  in {
                    storageEncryptionKeyFile = config.sops.secrets."services/authelia/storage_encryption_key".path;

                    # These are automatically generated and rotated!
                    jwtSecretFile = "${cfg.secretsDir}/jwt.key";
                    oidcHmacSecretFile = lib.mkIf oidcUsed "${cfg.secretsDir}/oidc-hmac.key";
                    oidcIssuerPrivateKeyFile = lib.mkIf oidcUsed "${cfg.secretsDir}/oidc-issuer.key";
                  };

                  environmentVariables = {
                    AUTHELIA_NOTIFIER_SMTP_PASSWORD_FILE = config.sops.secrets."services/authelia/smtp_password".path;
                  };

                  settings = {
                    theme = "dark";

                    server = {
                      address = "tcp://127.0.0.1:9091/";
                      disable_healthcheck = true;
                    };

                    log = {
                      level = "info";
                      format = "json";
                    };

                    totp = {
                      issuer = cfg.domain.base;
                    };

                    authentication_backend = {
                      password_reset = {
                        disable = true;
                      };

                      password_change = {
                        disable = true;
                      };

                      file = {
                        inherit (config.sops.secrets."services/authelia/users_database") path;
                      };
                    };

                    regulation = {
                      modes = ["ip"];
                      max_retries = 3;
                      find_time = "2m";
                      ban_time = "10m";
                    };

                    session = {
                      name = cfg.sessionName;

                      same_site = "lax";
                      inactivity = "15m";
                      expiration = "1h";
                      remember_me = "1M";

                      cookies = [
                        {
                          domain = cfg.domain.base;
                          authelia_url = "https://${cfg.domain}";
                          default_redirection_url = "https://www.${cfg.domain.base}";
                        }
                      ];
                    };

                    storage = {
                      local = {
                        path = "/var/lib/authelia-main/db.sqlite3";
                      };
                    };

                    notifier = {
                      disable_startup_check = false;

                      smtp = {
                        address = cfg.smtp.address;
                        username = cfg.smtp.username;
                        sender = "Authelia <${cfg.smtp.username}>";
                        identifier = "${cfg.domain}";
                        subject = "[Authelia] {title}";
                      };
                    };

                    access_control = {
                      default_policy = "deny";
                      rules = [
                        {
                          domain = "*.${cfg.domain.base}";
                          policy = "two_factor";
                        }
                      ];
                    };
                  };
                };
              };
            };
          };

          systemd = {
            services = let
              generateSecret = target: generator: force: let
                secret = "${cfg.secretsDir}/${target}";
                guardedReplace = replaceScript:
                  if !force
                  then ''
                    if [[ ! -s "${secret}" ]]; then
                      ${replaceScript}
                    fi
                  ''
                  else replaceScript;
              in
                guardedReplace
                ''
                  tmp=$(${lib.getExe' pkgs.coreutils "mktemp"} "${cfg.secretsDir}/tmp.XXXXXX")
                  ${generator "$tmp"}
                  ${lib.getExe' pkgs.coreutils "chmod"} 0600 "$tmp"
                  ${lib.getExe' pkgs.coreutils "mv"} "$tmp" "${secret}"
                '';
            in {
              authelia-main = {
                serviceConfig = {
                  MemoryMax = "512M";
                };
              };

              authelia-init-secrets = {
                description = "Generate missing Authelia rotatable secrets";

                before = ["authelia-main.service"];
                requiredBy = ["authelia-main.service"];
                wantedBy = ["multi-user.target"];

                serviceConfig = {
                  Type = "oneshot";
                  RemainAfterExit = true;
                  ExecStart = pkgs.writeShellScript "authelia-init-secrets" ''
                    set -euo pipefail
                        
                    umask 077
                    ${lib.getExe' pkgs.coreutils "mkdir"} -p "${cfg.secretsDir}"
                    ${lib.getExe' pkgs.coreutils "chmod"} 0700 "${cfg.secretsDir}"

                    ${generateSecret "jwt.key" (file: "${lib.getExe pkgs.openssl} rand -hex 64 > \"${file}\"") false}
                    ${generateSecret "oidc-hmac.key" (file: "${lib.getExe pkgs.openssl} rand -hex 64 > \"${file}\"") false}
                    ${generateSecret "oidc-issuer.key" (file: "${lib.getExe pkgs.openssl} genrsa -out \"${file}\" 4096 2>/dev/null") false}
                  '';
                };
              };

              # Periodic rotation service + timer
              authelia-rotate-secrets = {
                description = "Rotate Authelia JWT and OIDC signing secrets";

                after = ["authelia-init-secrets.service"];

                serviceConfig = {
                  Type = "oneshot";
                  ExecStart = pkgs.writeShellScript "authelia-rotate-secrets" ''
                    set -euo pipefail

                    umask 077
                    ${lib.getExe' pkgs.coreutils "mkdir"} -p "${cfg.secretsDir}"
                    ${lib.getExe' pkgs.coreutils "chmod"} 0700 "${cfg.secretsDir}"

                    ${generateSecret "jwt.key" (file: "${lib.getExe pkgs.openssl} rand -hex 64 > \"${file}\"") true}
                    ${generateSecret "oidc-hmac.key" (file: "${lib.getExe pkgs.openssl} rand -hex 64 > \"${file}\"") true}
                    ${generateSecret "oidc-issuer.key" (file: "${lib.getExe pkgs.openssl} genrsa -out \"${file}\" 4096 2>/dev/null") true}

                    ${lib.getExe' pkgs.systemd "systemctl"} try-restart authelia-main.service
                  '';
                };
              };
            };

            timers.authelia-rotate-secrets = {
              description = "Periodically rotate Authelia JWT and OIDC secrets";
              wantedBy = ["timers.target"];
              timerConfig = {
                OnCalendar = "*-*-01 04:00:00";
                Persistent = true;
              };
            };
          };
        };
      };

      autheliaFail2ban = {lib, ...}: {
        config = {
          services = {
            fail2ban = {
              jails = {
                authelia = {
                  settings = {
                    enabled = true;
                    backend = "systemd";
                    journalmatch = "_SYSTEMD_UNIT=authelia-main.service";
                    port = "http,https";
                    filter = "authelia";
                    usedns = "no";
                    maxretry = 3;
                    findtime = 600;
                    bantime = "2h";
                  };
                };
              };
            };
          };

          environment = {
            etc = {
              "fail2ban/filter.d/authelia.local" = {
                text = lib.mkDefault (lib.mkAfter ''
                  [INCLUDES]
                  before = common.conf

                  [Definition]
                  _daemon = authelia
                  failregex = ^%(__prefix_line)s\{(?>.*?"level":"error")(?>.*?"msg":"Unsuccessful (?:1FA|TOTP|Duo|WebAuthn|Passkey|Password) authentication attempt by user (?:[^"\\]|\\.)+")(?>.*?"remote_ip":"<ADDR>")
                              ^%(__prefix_line)s\{(?>.*?"level":"error")(?>.*?"msg":"Error occurred validating user session elevation One-Time Code challenge for user (?:[^"\\]|\\.)+")(?>.*?"remote_ip":"<ADDR>")
                '');
              };
            };
          };
        };
      };

      autheliaBorgbackup = {
        lib,
        pkgs,
        config,
        ...
      }: {
        config = {
          assertions = [
            {
              assertion = let wrapper = config.services.borgbackup.jobs."authelia".wrapper; in wrapper != null && wrapper != "";
              message = ''
                The wrapper is needed for restore commands,
                it also makes things a lot easier.
              '';
            }
          ];

          environment.systemPackages = let
            rootCheck = ''
              if [[ $EUID -ne 0 ]]; then
                echo "Restore must be run as root." >&2
                exit 1
              fi
            '';

            # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.wrapper
            wrapper = config.services.borgbackup.jobs."authelia".wrapper;

            # FIXME: This is kind of shit.
            baseSetup = x: ''
              umask 0077

              STAGING_DIR="$(mktemp -d /run/authelia-restore.XXXXXX)"
              cleanup() {
                rm -rf "$STAGING_DIR"
                rm -f /var/lib/authelia-main/.db.sqlite3.restore
              }
              trap cleanup EXIT

              cd "$STAGING_DIR"
              ${wrapper} extract -- ::"${x}" authelia/db.sqlite3

              if [[ -L "$STAGING_DIR/authelia" || -L "$STAGING_DIR/authelia/db.sqlite3" || ! -f "$STAGING_DIR/authelia/db.sqlite3" ]]; then
                echo "Extracted archive is missing a regular file at authelia/db.sqlite3; aborting without modifying live data." >&2
                exit 1
              fi

              INTEGRITY="$(${lib.getExe pkgs.sqlite} -readonly "$STAGING_DIR/authelia/db.sqlite3" "PRAGMA integrity_check;")"
              if [[ "$INTEGRITY" != "ok" ]]; then
                echo "Extracted database failed integrity check: $INTEGRITY" >&2
                exit 1
              fi

              if systemctl is-active --quiet authelia-main.service; then
                echo "Authelia service is active!"
                echo "Stopping authelia-main service."

                systemctl stop authelia-main.service
              fi

              install -d -o authelia-main -g authelia-main -m 0700 /var/lib/authelia-main
              install -o authelia-main -g authelia-main -m 0600 "$STAGING_DIR/authelia/db.sqlite3" /var/lib/authelia-main/.db.sqlite3.restore
              mv -f /var/lib/authelia-main/.db.sqlite3.restore /var/lib/authelia-main/db.sqlite3
              rm -f /var/lib/authelia-main/db.sqlite3-wal /var/lib/authelia-main/db.sqlite3-shm /var/lib/authelia-main/db.sqlite3-journal

              echo "Authelia restore complete."
              echo "authelia-main.service has been left stopped."
              echo "After inspecting the restored state, start it manually:"
              echo "  systemctl start authelia-main.service"
            '';

            restoreAutheliaScript = pkgs.writeShellApplication {
              name = "authelia-restore";
              text =
                ''
                  if [[ "$#" -ne 1 || -z "$1" ]]; then
                    echo "Illegal number of parameters." >&2
                    echo "Usage: authelia-restore ARCHIVE" >&2
                    exit 1
                  fi
                ''
                + rootCheck
                + (baseSetup "$1");
            };

            restoreLatestAutheliaScript = pkgs.writeShellApplication {
              name = "authelia-restore-latest";
              runtimeInputs = [pkgs.gawk];
              text =
                ''
                  if [[ "$#" -ne 0 ]]; then
                    echo "Usage: authelia-restore-latest" >&2
                    exit 1
                  fi
                ''
                + rootCheck
                + ''
                  ARCHIVE="$(${wrapper} list --last 1 --short)"
                  if [[ -z "$ARCHIVE" ]]; then
                    echo "No archives found." >&2
                    exit 1
                  fi
                ''
                + (baseSetup "$ARCHIVE");
            };
          in [
            restoreAutheliaScript
            restoreLatestAutheliaScript
          ];

          services = {
            borgbackup = {
              jobs."authelia" = let
                borg = config.features.borg;
              in {
                repo = "authelia-backup";
                archiveBaseName = "authelia-archive";

                doInit = true;
                startAt = "*-*-* 3:00:00";

                prune.keep = {
                  daily = 7;
                  weekly = 4;
                  monthly = 6;
                };

                encryption = {
                  inherit (borg.encryption) mode passCommand;
                };

                inherit (borg) environment;

                privateTmp = true;

                readWritePaths = ["/var/lib/authelia-main"];

                preHook = ''
                  umask 0077
                  mkdir -m 0700 /tmp/authelia
                  ${lib.getExe pkgs.sqlite} /var/lib/authelia-main/db.sqlite3 "VACUUM INTO '/tmp/authelia/db.sqlite3'"
                  chown -R authelia-main:authelia-main /tmp/authelia
                '';

                # https://borgbackup.readthedocs.io/en/stable/usage/create.html
                # Backup /tmp/authelia/, but strip path prefix using the slashdot hack
                paths = ["/tmp/./authelia/"];

                postHook = ''
                  rm -rf /tmp/authelia
                '';
              };
            };
          };
        };
      };

      autheliaNginx = {
        lib,
        config,
        ...
      }: let
        cfg = config.features.authelia;
        authzLocation = "/internal/authelia/authz";
      in {
        options = {
          services = {
            nginx = {
              virtualHosts = lib.mkOption {
                type = lib.types.attrsOf (lib.types.submodule ({config, ...}: {
                  options = {
                    authelia = {
                      forwardAuth = lib.mkEnableOption ''
                        Enable authelia for this virtual host.
                      '';
                    };

                    locations = lib.mkOption {
                      type = lib.types.attrsOf (lib.types.submodule ({name, ...}: {
                        options = {
                          authelia = {
                            request = lib.mkOption {
                              type = lib.types.nullOr (lib.types.listOf (lib.types.enum ["user" "groups" "name" "email"]));
                              default = null;
                            };
                          };
                        };

                        config = lib.mkIf (config.authelia.forwardAuth && name != "= ${authzLocation}") {
                          extraConfig = lib.mkAfter (
                            lib.concatLines [
                              # Always clear user provided remotes.
                              ''
                                proxy_cache_bypass $cookie_${cfg.sessionName};
                                proxy_no_cache $cookie_${cfg.sessionName};

                                proxy_set_header Remote-User "";
                                proxy_set_header Remote-Groups "";
                                proxy_set_header Remote-Name "";
                                proxy_set_header Remote-Email "";
                              ''
                              (
                                if (config.locations.${name}.authelia.request != null)
                                then let
                                  setAuthRequest = attribute:
                                    lib.optionalString
                                    (lib.elem attribute config.locations.${name}.authelia.request)
                                    ''
                                      auth_request_set ${"$"}${attribute} $upstream_http_remote_${attribute};
                                    '';

                                  setRemoteHeader = attribute: let
                                    remote = {
                                      user = "Remote-User";
                                      groups = "Remote-Groups";
                                      name = "Remote-Name";
                                      email = "Remote-Email";
                                    };
                                  in
                                    lib.optionalString
                                    (lib.elem attribute config.locations.${name}.authelia.request)
                                    ''
                                      proxy_set_header ${remote.${attribute}} ${"$"}${attribute};
                                    '';
                                in
                                  lib.strings.concatLines
                                  [
                                    # Send a subrequest to Authelia to verify if the user is authenticated and has permission to access the resource.
                                    ''
                                      auth_request ${authzLocation};
                                    ''
                                    # Save the upstream metadata response headers from Authelia to variables.
                                    (setAuthRequest "user")
                                    (setAuthRequest "groups")
                                    (setAuthRequest "name")
                                    (setAuthRequest "email")

                                    # Inject the metadata response headers from the variables into the request made to the backend.
                                    (setRemoteHeader "user")
                                    (setRemoteHeader "groups")
                                    (setRemoteHeader "name")
                                    (setRemoteHeader "email")

                                    # Modern Method: Set the $redirection_url to the Location header of the response to the Authz endpoint.
                                    # Modern Method: When there is a 401 response code from the authz endpoint redirect to the $redirection_url.
                                    ''
                                      auth_request_set $redirection_url $upstream_http_location;
                                      error_page 401 =302 $redirection_url;
                                    ''
                                  ]
                                else ""
                              )
                            ]
                          );
                        };
                      }));
                    };
                  };

                  config = lib.mkIf config.authelia.forwardAuth {
                    locations = {
                      "= ${authzLocation}" = {
                        proxyPass = "http://127.0.0.1:9091/api/authz/auth-request";
                        recommendedProxySettings = false;

                        extraConfig = ''
                          ## Essential Proxy Configuration
                          internal;

                          ## Headers
                          ## The headers starting with X-* are required.
                          proxy_set_header X-Original-Method $request_method;
                          proxy_set_header X-Original-URL $scheme://$host$request_uri;
                          proxy_set_header X-Forwarded-For $remote_addr;
                          proxy_set_header Content-Length "";
                          proxy_set_header Connection "";

                          ## Basic Proxy Configuration
                          proxy_pass_request_body off;
                          proxy_next_upstream error timeout invalid_header http_500 http_502 http_503; # Timeout if the real server is dead
                          proxy_redirect http:// $scheme://;
                          proxy_http_version 1.1;
                          proxy_cache_bypass $cookie_${cfg.sessionName};
                          proxy_no_cache $cookie_${cfg.sessionName};
                          proxy_buffers 4 32k;
                          client_body_buffer_size 128k;

                          ## Advanced Proxy Configuration
                          send_timeout 5m;
                          proxy_read_timeout 240;
                          proxy_send_timeout 240;
                          proxy_connect_timeout 240;
                        '';
                      };
                    };
                  };
                }));
              };
            };
          };
        };

        config = {
          services = {
            authelia = {
              instances = {
                main = {
                  settings = {
                    server = {
                      endpoints =
                        lib.mkIf (
                          lib.any (vhost: vhost.authelia.forwardAuth) (lib.attrValues
                            config.services.nginx.virtualHosts)
                        ) {
                          authz = {
                            auth-request = {
                              implementation = "AuthRequest";

                              authn_strategies = [
                                {name = "CookieSession";}
                              ];
                            };
                          };
                        };
                    };
                  };
                };
              };
            };

            nginx = {
              virtualHosts = {
                "${cfg.domain}" = {
                  useACMEHost = config.features.nginx.domain;
                  forceSSL = true;

                  extraConfig = ''
                    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
                  '';

                  locations = {
                    "/" = {
                      proxyPass = "http://127.0.0.1:9091";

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
                        proxy_http_version 1.1;
                        proxy_cache_bypass $cookie_${cfg.sessionName};
                        proxy_no_cache $cookie_${cfg.sessionName};
                        proxy_buffers 4 32k;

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
        };
      };

      autheliaPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/authelia-main";
                user = "authelia-main";
                group = "authelia-main";
                mode = "0700";
              }
              {
                directory = "/var/lib/authelia-secrets";
                user = "root";
                group = "root";
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
