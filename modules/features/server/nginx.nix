{
  self,
  inputs,
  ...
}: {
  flake = {
    nixosModules = {
      nginx = {
        imports = with self.nixosModules; [
          nginxBase
          nginxFail2ban
        ];
      };

      nginxBase = {
        lib,
        pkgs,
        config,
        ...
      }: {
        options = {
          features = {
            nginx = {
              domain = lib.mkOption {
                type = lib.types.singleLineStr;
              };

              ssl = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Whether to enable HTTPS/ACME TLS for nginx virtual hosts.";
              };
            };
          };
        };

        config = let
          cfg = config.features.nginx;

          # https://cheatsheetseries.owasp.org/cheatsheets/HTTP_Headers_Cheat_Sheet.html
          # https://cheatsheetseries.owasp.org/cheatsheets/Content_Security_Policy_Cheat_Sheet.html
          cspOptions = [
            "child-src 'none';"
            "connect-src 'none';"
            "font-src 'none';"
            "img-src 'self';"
            "manifest-src 'none';"
            "media-src 'none';"
            "prefetch-src 'none';"
            "object-src 'none';"
            "script-src 'none';"
            "script-src-elem 'none';"
            "script-src-attr 'none';"
            "style-src 'self';"
            "style-src-elem 'self';"
            "style-src-attr 'self';"
            "default-src 'self';"
            "base-uri 'none';"
            "plugin-types 'none';"
            "form-action 'none';"
            "frame-ancestors 'none';"
          ];

          httpSecurityHeaders = ''
            add_header "Strict-Transport-Security" "max-age=31536000; includeSubDomains; preload" always;

            add_header "X-Frame-Options" "DENY" always;

            add_header "X-Content-Type-Options" "nosniff" always;

            add_header "Content-Security-Policy" "${lib.strings.concatStringsSep " " cspOptions}" always;

            add_header "Cross-Origin-Opener-Policy" "same-origin" always;

            add_header "Cross-Origin-Embedder-Policy" "require-corp" always;

            add_header "Cross-Origin-Resource-Policy" "same-site" always;

            add_header "Permissions-Policy" "geolocation=(), camera=(), microphone=(), interest-cohort=()" always;
          '';
        in {
          services = {
            nginx = {
              enable = true;
              serverTokens = false;

              recommendedGzipSettings = true;
              recommendedOptimisation = true;
              recommendedProxySettings = true;
              recommendedTlsSettings = true;

              appendHttpConfig = ''
                limit_req_zone $binary_remote_addr zone=ip:10m rate=5r/s;
              '';

              virtualHosts.${cfg.domain} = {
                useACMEHost = lib.mkIf cfg.ssl cfg.domain;
                forceSSL = lib.mkIf cfg.ssl true;

                root = inputs.sefirah.packages.${pkgs.stdenv.hostPlatform.system}.default;

                extraConfig = httpSecurityHeaders;

                locations."/" = {
                  index = "index.html";
                  tryFiles = "$uri $uri/ /index.html";

                  extraConfig = ''
                    limit_req zone=ip burst=12 delay=8;
                    limit_req_status 418;
                  '';
                };
              };

              virtualHosts."*.${cfg.domain}" = {
                useACMEHost = lib.mkIf cfg.ssl cfg.domain;
                forceSSL = lib.mkIf cfg.ssl true;

                extraConfig = httpSecurityHeaders;

                globalRedirect = cfg.domain;
              };
            };
          };

          networking = {
            firewall = {
              enable = true;
              allowedTCPPorts = [
                80
                443
              ];
            };
          };

          users = {
            users = {
              "nginx".extraGroups = lib.mkIf cfg.ssl ["acme"];
            };
          };

          virtualisation = {
            vmVariant = {
              features = {
                nginx = {
                  ssl = lib.mkForce false;
                };
              };
            };
          };
        };
      };

      nginxFail2ban = {lib, ...}: {
        services = {
          fail2ban = {
            jails = {
              nginx = {
                settings = {
                  backend = "auto";
                  filter = "nginx";
                  logpath = "/var/log/nginx/access.log";

                  bantime = "2h";
                  maxretry = 5;
                  findtime = 600;
                };
              };
            };
          };
        };

        environment.etc = {
          "fail2ban/filter.d/nginx.local".text = lib.mkDefault (lib.mkAfter ''
            [Definition]
            failregex = ^<HOST>.*(GET /(wp-|admin|boaform|phpmyadmin|\.env|\.git)|\.(dll|so|cfm|asp)|(\?|&)(=PHPB8B5F2A0-3C92-11d3-A3A9-4C7B08C10000|=PHPE9568F36-D428-11d2-A769-00AA001ACF42|=PHPE9568F35-D428-11d2-A769-00AA001ACF42|=PHPE9568F34-D428-11d2-A769-00AA001ACF42)|\\x[0-9a-zA-Z]{2})
          '');
        };
      };
    };
  };
}
