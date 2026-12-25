{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      navidrome = {
        imports = [
          self.nixosModules.navidromeBase
          self.nixosModules.navidromeNginx
          self.nixosModules.navidromeAutheliaNginx
          self.nixosModules.navidromePersistent
        ];
      };

      navidromeBase = {
        lib,
        config,
        ...
      }: {
        options = {
          features = {
            navidrome = {
              domain = lib.mkOption {
                type = lib.types.singleLineStr;
              };
            };
          };
        };

        config = {
          sops = {
            secrets = lib.mkIf config.core.sops.enable {
              "services/navidrome/env" = {
                sopsFile = root + /secrets/services/navidrome.yaml;
              };
            };
          };

          services = {
            navidrome = {
              enable = true;

              # withPlugins = p: [
              # ];

              settings = {
                MusicFolder = "/var/lib/navidrome/music";
                # DB folder and also other data
                DataFolder = "/var/lib/navidrome/data";
                # error, warn, info, debug, trace
                LogLevel = "info";
                # BaseUrl = cfg.domain;

                EnableInsightsCollector = false; # FUCK you!
              };

              environmentFile = config.sops.secrects."services/navidrome/env".path;
            };
          };
        };
      };

      navidromeBorgbackup = {
      };

      navidromeNginx = {
        lib,
        config,
        ...
      }: {
        services = {
          nginx = {
            virtualHosts.${config.features.navidrome.domain} = {
              useACMEHost = lib.mkIf config.features.nginx.ssl config.features.nginx.domain;
              forceSSL = lib.mkIf config.features.nginx.ssl true;

              extraConfig = lib.optionalString config.features.nginx.ssl ''
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
              '';

              locations = {
                "/" = {
                  proxyPass = "http://127.0.0.1:${toString config.services.navidrome.settings.Port}";
                };
              };
            };
          };
        };
      };

      navidromeAutheliaNginx = {
        lib,
        config,
        ...
      }: {
        services = lib.mkIf config.services.authelia.instances.main.enable {
          navidrome = {
            settings = {
              ExtAuth = {
                TrustedSources = "127.0.0.1/32";
                UserHeader = "Remote-User";
              };
            };
          };

          nginx = {
            virtualHosts.${config.features.navidrome.domain} = {
              authelia = {
                enable = true;
              };

              locations = {
                "/" = {
                  recommendedProxySettings = false;

                  authelia = {
                    request = ["user"];
                    recommendedProxySettings = true;
                  };
                };
              };
            };
          };
        };
      };

      navidromePersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/navidrome";
                user = "navidrome";
                group = "navidrome";
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
