{self, ...}: {
  flake = {
    nixosModules = {
      nextcloud = {
        imports = [
          self.nixosModules.nextcloudBase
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
                type = lib.types.singleLineStr;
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
              hostName = cfg.domain;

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

            fail2ban = {
              enable = true;
              # The jail file defines how to handle the failed authentication attempts found by the Nextcloud filter
              # Ref: https://docs.nextcloud.com/server/latest/admin_manual/installation/harden_server.html#setup-a-filter-and-a-jail-for-nextcloud
              jails = {
                nextcloud.settings = {
                  # START modification to work with syslog instead of logile
                  backend = "systemd";
                  journalmatch = "SYSLOG_IDENTIFIER=Nextcloud";
                  # END modification to work with syslog instead of logile
                  enabled = true;
                  port = 443;
                  protocol = "tcp";
                  filter = "nextcloud";
                  maxretry = 3;
                  bantime = 86400;
                  findtime = 43200;
                };
              };
            };
          };

          environment.etc = {
            # Adapted failregex for syslogs
            "fail2ban/filter.d/nextcloud.local".text = pkgs.lib.mkDefault (pkgs.lib.mkAfter ''
              [Definition]
              failregex = ^.*"remoteAddr":"<HOST>".*"message":"Login failed:
                          ^.*"remoteAddr":"<HOST>".*"message":"Two-factor challenge failed:
                          ^.*"remoteAddr":"<HOST>".*"message":"Trusted domain error.
            '');
          };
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

            if [[ $(systemctl is-active --quiet nextcloud.service) -eq 0 ]]; then
              echo "Nextcloud service is active!"
              echo "Putting nextcloud service into maintenance mode."

              ${lib.getExe config.services.nextcloud.occ} maintenance:mode --on
            fi
          '';

          # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.wrapper
          wrapper = config.services.borgbackup.jobs."nextcloud".wrapper;

          baseSetup = x: let
            command = lib.getExe' pkgs.postgresql "psql";

            databaseCommand = sql: "${command} -d template1 -c \"${sql}\"";

            dropDatabaseCommand = databaseCommand "DROP DATABASE \"nextcloud\";";
            createDatabaseCommand = databaseCommand "CREATE DATABASE \"nextcloud\";";
            copyDataToDatabase = "${command} -d nextcloud -f /var/lib/nextcloud/nextcloud-database.bak";
          in ''
            rm -rf /var/lib/nextcloud/data
            rm -rf /var/lib/nextcloud/store-apps

            find /var/lib/nextcloud/config/ \! -type l -and \! -type d -delete

            cd /var/lib/
            ${wrapper} extract ::"${x}"

            ${lib.getExe' pkgs.util-linux "runuser"} -l postgres -c '${dropDatabaseCommand} ; ${createDatabaseCommand} ; ${copyDataToDatabase}' > /dev/null

            rm -rf /var/lib/nextcloud/nextcloud-database.bak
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
                    echo "Usage: vaultwarden-restore ARCHIVE"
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
              ''
              + (baseSetup "$ARCHIVE");
          })
        ];

        services = {
          borgbackup = {
            jobs."nextcloud" = {
              repo = config.features.borg.repo "nextcloud-backup";
              archiveBaseName = "nextcloud-archive";

              doInit = true;
              startAt = "*-*-* 3:00:00";

              encryption = {
                mode = config.features.borg.encryption.mode;
                passCommand = config.features.borg.encryption.passCommand;
              };

              environment = config.features.borg.environment;

              privateTmp = true;

              # https://search.nixos.org/options?channel=unstable&query=borgbackup&show=services.borgbackup.jobs.%3Cname%3E.readWritePaths
              # NOTE: Truning on maintance mode is done by writing to config.php and other things!!!!
              readWritePaths = ["/var/lib/nextcloud/"];

              # Because borg doesn't seem to have an option to ignore symlinks,
              # we filter them ourself.
              preHook = ''
                ${lib.getExe config.services.nextcloud.occ} maintenance:mode --on

                mkdir /tmp/nextcloud
                cp -rf /var/lib/nextcloud/config /tmp/nextcloud/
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

      nextcloudNginx = {config}: {
        services = {
          nginx = {
            virtualHosts.${config.features.nextcloud.domain} = {
              useACMEHost = config.features.nginx.host;
              forceSSL = true;
            };
          };
        };
      };

      nextcloudPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              "/var/lib/nextcloud/"
            ];
          };
        };
      };
    };
  };
}
