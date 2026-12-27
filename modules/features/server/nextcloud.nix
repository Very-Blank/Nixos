{self, ...}: {
  ## WARNING NOT MAINTAINED ANY MORE!
  flake = {
    nixosModules = {
      nextcloud = {
        imports = [
          self.nixosModules.nextcloudBase
          self.nixosModules.nextcloudFail2ban
          self.nixosModules.nextcloudNginx
          self.nixosModules.nextcloudBorgbackup
          self.nixosModules.nextcloudPersistent
        ];
      };

      nextcloudBase = {
        lib,
        pkgs,
        config,
        ...
      }: {
        options = {
          features = {
            nextcloud = {
              domain = lib.mkOption {
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "cloud";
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
          cfg = config.features.nextcloud;
        in {
          services = {
            nextcloud = {
              enable = true;
              package = pkgs.nextcloud35;
              hostName = "${cfg.domain}";

              extraApps = {
                inherit (config.services.nextcloud.package.packages.apps) calendar tasks bookmarks deck;
              };

              https = true;
              extraAppsEnable = true;
              configureRedis = true;
              maxUploadSize = "1G";
              database.createLocally = true;

              # A value of 2, e.g.,
              # will only run these background jobs between 02:00am UTC and 06:00am UTC.
              settings = {
                maintenance_window_start = 2;
              };

              phpOptions = {
                "opcache.interned_strings_buffer" = "16";
              };

              config = {
                # adminuser = config.hostname;
                # adminpassFile = config.sops.secrets."nextcloud/adminpass".path;
                dbtype = "pgsql";
              };
            };
          };
        };
      };

      nextcloudFail2ban = {lib, ...}: {
        services = {
          fail2ban = {
            # The jail file defines how to handle the failed authentication attempts found by the Nextcloud filter
            # Ref: https://docs.nextcloud.com/server/latest/admin_manual/installation/harden_server.html#setup-a-filter-and-a-jail-for-nextcloud
            jails = {
              nextcloud = {
                settings = {
                  enabled = true;

                  backend = "systemd";
                  journalmatch = "SYSLOG_IDENTIFIER=Nextcloud";

                  port = "http,https";
                  protocol = "tcp";
                  filter = "nextcloud";

                  maxretry = 3;
                  bantime = 86400;
                  findtime = 43200;
                };
              };
            };
          };
        };

        environment.etc = {
          # Adapted failregex for syslogs
          "fail2ban/filter.d/nextcloud.local".text = lib.mkDefault (lib.mkAfter ''
            [Definition]
            failregex = ^.*"remoteAddr":"<HOST>".*"message":"Login failed:
                        ^.*"remoteAddr":"<HOST>".*"message":"Two-factor challenge failed:
                        ^.*"remoteAddr":"<HOST>".*"message":"Trusted domain error.
          '');
        };
      };

      nextcloudBorgbackup = {
        lib,
        pkgs,
        config,
        ...
      }: {
        environment.systemPackages = let
          safetyCheck = ''
            if [[ $EUID -ne 0 ]]; then
              echo "Restore must be run as root." >&2
              exit 1
            fi

            if systemctl is-active --quiet phpfpm-nextcloud.service; then
              echo "Nextcloud service is active!"
              echo "Putting nextcloud into maintenance mode and stopping phpfpm-nextcloud.service."

              ${lib.getExe config.services.nextcloud.occ} maintenance:mode --on
              systemctl stop phpfpm-nextcloud.service
            fi

            if systemctl is-active --quiet nextcloud-cron.timer; then
              echo "Stopping nextcloud-cron.timer."
              systemctl stop nextcloud-cron.timer
            fi
          '';

          # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.wrapper
          wrapper = config.services.borgbackup.jobs."nextcloud".wrapper;

          baseSetup = x: let
            command = lib.getExe' pkgs.postgresql "psql";

            databaseCommand = sql: "${command} -d template1 -c \"${sql}\"";

            dropDatabaseCommand = databaseCommand "DROP DATABASE IF EXISTS \"nextcloud\";";
            createDatabaseCommand = databaseCommand "CREATE DATABASE \"nextcloud\" OWNER \"nextcloud\";";
          in ''
            STAGING_DIR="$(mktemp -d /tmp/nextcloud-restore.XXXXXX)"
            cleanup() {
              rm -rf "$STAGING_DIR"
            }
            trap cleanup EXIT

            cd "$STAGING_DIR"
            ${wrapper} extract ::"${x}"

            if [[ ! -f "$STAGING_DIR/nextcloud/nextcloud-database.bak" ]]; then
              echo "Extracted archive is missing nextcloud/nextcloud-database.bak; aborting without modifying live data." >&2
              exit 1
            fi

            if [[ -d "$STAGING_DIR/nextcloud/data" ]]; then
              rm -rf /var/lib/nextcloud/data
              mv "$STAGING_DIR/nextcloud/data" /var/lib/nextcloud/data
            fi

            if [[ -d "$STAGING_DIR/nextcloud/store-apps" ]]; then
              rm -rf /var/lib/nextcloud/store-apps
              mv "$STAGING_DIR/nextcloud/store-apps" /var/lib/nextcloud/store-apps
            fi

            if [[ -d "$STAGING_DIR/nextcloud/config" ]]; then
              find /var/lib/nextcloud/config/ \! -type l -and \! -type d -delete
              cp -a "$STAGING_DIR/nextcloud/config/." /var/lib/nextcloud/config/
            fi

            ${lib.getExe' pkgs.util-linux "runuser"} -l postgres -c '${dropDatabaseCommand} && ${createDatabaseCommand}' > /dev/null
            ${lib.getExe' pkgs.util-linux "runuser"} -l postgres -c '${command} -v ON_ERROR_STOP=1 -d nextcloud' < "$STAGING_DIR/nextcloud/nextcloud-database.bak" > /dev/null

            echo "Nextcloud restore complete."
            echo "Services have been left stopped and maintenance mode has been left enabled."
            echo "After inspecting the restored state, bring services back up manually:"
            echo "  systemctl start phpfpm-nextcloud.service nextcloud-cron.timer"
            echo "  nextcloud-occ maintenance:mode --off"
          '';
        in [
          (
            pkgs.writeShellApplication {
              name = "nextcloud-restore";
              runtimeInputs = [pkgs.borgbackup];
              text =
                ''
                  if [[ "$#" -ne 1 ]]; then
                    echo "Illegal number of parameters."
                    echo "Usage: nextcloud-restore ARCHIVE"
                    exit 1
                  fi
                ''
                + safetyCheck
                + (baseSetup "$1");
            }
          )
          (pkgs.writeShellApplication {
            name = "nextcloud-restore-latest";
            runtimeInputs = [pkgs.borgbackup];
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
          })
        ];

        services = {
          borgbackup = {
            jobs."nextcloud" = {
              repo = "nextcloud-backup";
              archiveBaseName = "nextcloud-archive";

              doInit = true;
              startAt = "*-*-* 3:00:00";

              prune.keep = {
                daily = 7;
                weekly = 4;
                monthly = 6;
              };

              encryption = {
                inherit (config.features.borg.encryption) mode passCommand;
              };

              inherit (config.features.borg) environment;

              privateTmp = true;

              # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.readWritePaths
              # NOTE: Truning on maintance mode is done by writing to config.php and other things!!!!
              readWritePaths = ["/var/lib/nextcloud/"];

              # Because borg doesn't seem to have an option to ignore symlinks,
              # we filter them ourself.
              preHook = ''
                umask 0077
                ${lib.getExe config.services.nextcloud.occ} maintenance:mode --on

                mkdir -m 0700 /tmp/nextcloud
                cp -a /var/lib/nextcloud/config /tmp/nextcloud/
                find /tmp/nextcloud/config/ -type l -delete

                ${lib.getExe' pkgs.util-linux "runuser"} -l postgres -c '${lib.getExe' pkgs.postgresql "pg_dump"} -d nextcloud' > /tmp/nextcloud/nextcloud-database.bak

                chown -R nextcloud:nextcloud /tmp/nextcloud
              '';

              # NOTE: Missing: "/var/lib/./nextcloud/themes/"
              # As I don't have it, and it's creating "failed" archives when it's missing.
              paths = [
                "/tmp/./nextcloud/"
                "/var/lib/./nextcloud/data/"
                "/var/lib/./nextcloud/store-apps/"
              ];

              postHook = ''
                ${lib.getExe config.services.nextcloud.occ} maintenance:mode --off

                rm -r /tmp/nextcloud
              '';
            };
          };
        };
      };

      nextcloudNginx = {config, ...}: let
        cfg = config.features.nextcloud;
      in {
        services = {
          nginx = {
            virtualHosts."${cfg.domain}" = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;
            };
          };
        };
      };

      nextcloudPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/nextcloud";
                user = "nextcloud";
                group = "nextcloud";
                mode = "0750";
              }
              {
                directory = "/var/lib/postgresql";
                user = "postgres";
                group = "postgres";
                mode = "0750";
              }
            ];
          };
        };
      };
    };
  };
}
