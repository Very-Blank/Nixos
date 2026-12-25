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
            secrects = lib.mkIf config.core.sops.enable {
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

              environmentFile = lib.mkIf config.core.sops.enable config.sops.secrects."services/navidrome/env".path;
            };
          };
        };
      };

      navidromeBorgbackup = {
      };

      navidromeNginx = {config, ...}: {
        services = {
          nginx = {
            virtualHosts.${config.features.navidrome.domain} = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;

              extraConfig = ''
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

      navidromeAutheliaNginx = {config, ...}: {
        services = {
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
