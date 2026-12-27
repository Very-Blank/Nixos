# NOT USED UNTILL IT'S POSSIBLE TO CONFIGURE OIDC DECLARATIVELY
{
  self,
  root,
  ...
}: {
  flake = {
    nixosModules = {
      navidrome = {
        imports = with self.nixosModules; [
          navidromeBase
          navidromeNginx
          navidromeAutheliaNginx
          navidromePersistent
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
                type = lib.types.submodule {
                  options = {
                    base = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                    };

                    child = lib.mkOption {
                      type = lib.types.nonEmptyStr;
                      default = "music";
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

        config = {
          sops = {
            secrets = lib.mkIf config.core.sops.enable {
              "services/navidrome/env" = {
                sopsFile = root + /secrets/services/navidrome.yaml;
                restartUnits = ["navidrome.service"];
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

              environmentFile = lib.mkIf config.core.sops.enable config.sops.secrets."services/navidrome/env".path;
            };
          };
        };
      };

      navidromeBorgbackup = {
      };

      navidromeNginx = {config, ...}: let
        cfg = config.features.navidrome;
      in {
        services = {
          nginx = {
            virtualHosts."${cfg.domain}" = {
              useACMEHost = config.features.nginx.domain;
              forceSSL = true;

              extraConfig = ''
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
              '';

              locations = {
                "/" = {
                  proxyPass = "http://127.0.0.1:${toString config.services.navidrome.settings.Port}";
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
                    proxy_buffering off;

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

      navidromeAutheliaNginx = {config, ...}: let
        cfg = config.features.navidrome;
      in {
        services = {
          navidrome = {
            settings = {
              ExtAuth = {
                TrustedSources = "127.0.0.1/32";
                UserHeader = "Remote-User";
                LogoutURL = "https://${config.features.authelia.domain}/logout";
              };
            };
          };

          nginx = {
            virtualHosts."${cfg.domain}" = {
              authelia = {
                forwardAuth = true;
              };

              locations = {
                "/" = {
                  authelia = {
                    request = ["user"];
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
