{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      vaultwarden = {
        imports = with self.nixosModules; [
          vaultwardenBase
          vaultwardenFail2ban
          vaultwardenNginx
          vaultwardenBorgbackup
          vaultwardenPersistent
        ];
      };

      vaultwardenBase = {
        lib,
        config,
        ...
      }: {
        options = {
          features = {
            vaultwarden = {
              domain = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "vault";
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
          cfg = config.features.vaultwarden;
        in {
          sops = {
            secrets = {
              "services/vaultwarden/env".sopsFile = root + /secrets/services/vaultwarden.yaml;
            };
          };

          services.vaultwarden = {
            enable = true;
            environmentFile = config.sops.secrets."services/vaultwarden/env".path;

            config = {
              DOMAIN = "https://${cfg.domain}";
              SIGNUPS_ALLOWED = false;

              ROCKET_ADDRESS = "127.0.0.1";
              ROCKET_PORT = 8222;
              LOG_LEVEL = "warn";
            };
          };
        };
      };

      vaultwardenFail2ban = {lib, ...}: {
        services = {
          fail2ban = {
            jails = {
              vaultwarden = {
                settings = {
                  backend = "systemd";
                  journalmatch = "_SYSTEMD_UNIT=vaultwarden.service";
                  port = "http,https";
                  filter = "vaultwarden";
                  maxretry = 5;
                  findtime = 600;
                  bantime = "2h";
                };
              };
            };
          };
        };

        environment.etc = {
          "fail2ban/filter.d/vaultwarden.local".text = lib.mkDefault (lib.mkAfter ''
            [Definition]
            failregex = ^\[.*\]\[vaultwarden::api::identity\]\[ERROR\] Username or (?:password|access code) is incorrect\. Try again\. IP: <HOST>\.
                        ^\[.*\]\[vaultwarden::api::admin\]\[ERROR\] Invalid admin token\. IP: <HOST>$
          '');
        };
      };

      vaultwardenBorgbackup = {
        lib,
        pkgs,
        config,
        ...
      }: {
        config = {
          assertions = [
            {
              assertion = let wrapper = config.services.borgbackup.jobs."vaultwarden".wrapper; in wrapper != null && wrapper != "";
              message = ''
                The wrapper is needed for restore commands,
                it also makes things a lot easier.
              '';
            }
          ];

          environment.systemPackages = let
            safetyCheck = ''
              if [[ $EUID -ne 0 ]]; then
                echo "Restore must be run as root." >&2
                exit 1
              fi

              if systemctl is-active --quiet vaultwarden.service; then
                echo "Vaultwarden service is active!"
                echo "Stopping vaultwarden service."

                systemctl stop vaultwarden.service
              fi
            '';

            # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.wrapper
            wrapper = config.services.borgbackup.jobs."vaultwarden".wrapper;

            baseSetup = x: ''
              tmp="$(mktemp -d /tmp/vaultwarden-restore.XXXXXX)"

              trap 'rm -rf "\$tmp"' EXIT

              cd "$tmp"
              ${wrapper} extract ::"${x}"

              if [[ ! -f "$tmp/vaultwarden/db.sqlite3" ]]; then
                echo "Extracted archive is missing vaultwarden/db.sqlite3; aborting without modifying live data." >&2
                exit 1
              fi

              rm -f /var/lib/vaultwarden/db.sqlite3*
              mv "$tmp/vaultwarden/db.sqlite3" /var/lib/vaultwarden/db.sqlite3

              if [[ -d "$tmp/vaultwarden/attachments" ]]; then
                rm -rf /var/lib/vaultwarden/attachments
                mv "$tmp/vaultwarden/attachments" /var/lib/vaultwarden/attachments
              fi

              echo "Vaultwarden restore complete."
              echo "vaultwarden.service has been left stopped."
              echo "After inspecting the restored state, start it manually:"
              echo "  systemctl start vaultwarden.service"
            '';

            restoreVaultScript = pkgs.writeShellApplication {
              name = "vaultwarden-restore";
              runtimeInputs = [pkgs.coreutils pkgs.systemd];
              text =
                ''
                  if [[ "$#" -ne 1 ]]; then
                    echo "Illegal number of parameters."
                    echo "Usage: vaultwarden-restore ARCHIVE"
                    exit 1
                  fi
                ''
                + safetyCheck
                + (baseSetup "$1");
            };

            restoreLatestVaultScript = pkgs.writeShellApplication {
              name = "vaultwarden-restore-latest";
              runtimeInputs = [pkgs.coreutils pkgs.systemd];
              text =
                safetyCheck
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
            restoreVaultScript
            restoreLatestVaultScript
          ];

          services = {
            borgbackup = {
              jobs."vaultwarden" = let
                borg = config.features.borg;
              in {
                repo = "vaultwarden-backup";
                archiveBaseName = "vaultwarden-archive";

                doInit = true; # This just makes things easier.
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

                readWritePaths = ["/var/lib/vaultwarden"];

                preHook = ''
                  umask 0077
                  mkdir -m 0700 /tmp/vaultwarden
                  ${lib.getExe pkgs.sqlite} /var/lib/vaultwarden/db.sqlite3 "VACUUM INTO '/tmp/vaultwarden/db.sqlite3'"
                  if [ -d /var/lib/vaultwarden/attachments ]; then
                      cp -a /var/lib/vaultwarden/attachments /tmp/vaultwarden/attachments
                  fi

                  chown -R vaultwarden:vaultwarden /tmp/vaultwarden
                '';

                # https://borgbackup.readthedocs.io/en/stable/usage/create.html
                # Backup /tmp/vaultwarden/, but strip path prefix using the slashdot hack
                paths = ["/tmp/./vaultwarden/"];

                postHook = ''
                  rm -r /tmp/vaultwarden
                '';
              };
            };
          };
        };
      };

      vaultwardenNginx = {config, ...}: let
        cfg = config.features.vaultwarden;
      in {
        services = {
          nginx = {
            virtualHosts."${cfg.domain}" = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;

              extraConfig = ''
                add_header X-Frame-Options "SAMEORIGIN" always;
                add_header Referrer-Policy "same-origin" always;
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
              '';

              locations = {
                "/" = {
                  proxyPass = "http://127.0.0.1:${toString config.services.vaultwarden.config.ROCKET_PORT}";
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
                    # This is set by proxyWebsockets.
                    # proxy_http_version 1.1;
                    proxy_buffers 64 256k;

                    ## Advanced Proxy Configuration
                    send_timeout 5m;
                    proxy_read_timeout 360;
                    proxy_send_timeout 360;
                    proxy_connect_timeout 360;
                  '';
                };

                "= /identity/connect/token" = {
                  proxyPass = "http://127.0.0.1:${toString config.services.vaultwarden.config.ROCKET_PORT}";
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
                    proxy_buffers 64 256k;

                    ## Advanced Proxy Configuration
                    send_timeout 5m;
                    proxy_read_timeout 360;
                    proxy_send_timeout 360;
                    proxy_connect_timeout 360;

                    limit_req zone=ip burst=5 nodelay;
                  '';
                };

                "^~ /admin" = {
                  proxyPass = "http://127.0.0.1:${toString config.services.vaultwarden.config.ROCKET_PORT}";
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
                    proxy_buffers 64 256k;

                    ## Advanced Proxy Configuration
                    send_timeout 5m;
                    proxy_read_timeout 360;
                    proxy_send_timeout 360;
                    proxy_connect_timeout 360;

                    limit_req zone=ip burst=5 nodelay;

                    ## Allow only lan connections.
                    ## This is pretty loose.
                    allow 192.168.0.0/16;
                    deny all;
                  '';
                };
              };
            };
          };
        };
      };

      vaultwardenPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/vaultwarden";
                user = "vaultwarden";
                group = "vaultwarden";
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
