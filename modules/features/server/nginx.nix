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
                type = lib.types.nonEmptyStr;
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
              recommendedTlsSettings = true;

              # NEVER FUCkING USE THIS BREAKS FUCKING EVERYTHING EVERY WHERE.
              recommendedProxySettings = false;

              appendHttpConfig = ''
                limit_req_zone $binary_remote_addr zone=ip:10m rate=5r/s;
              '';

              virtualHosts = {
                "_" = {
                  default = true;
                  rejectSSL = true;

                  locations = {
                    "/" = {
                      return = "444";
                    };
                  };
                };

                "www.${cfg.domain}" = {
                  useACMEHost = cfg.domain;
                  forceSSL = true;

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

                "${cfg.domain}" = {
                  useACMEHost = cfg.domain;
                  forceSSL = true;

                  extraConfig = httpSecurityHeaders;

                  globalRedirect = "www.${cfg.domain}";
                };

                "*.${cfg.domain}" = {
                  useACMEHost = cfg.domain;
                  forceSSL = true;

                  extraConfig = httpSecurityHeaders;

                  globalRedirect = "www.${cfg.domain}";
                };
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
              nginx.extraGroups = [
                config.security.acme.certs.${cfg.domain}.group
              ];
            };
          };
        };
      };

      nginxFail2ban = {
        services = {
          fail2ban = {
            jails = {
              nginx = {
                settings = {
                  backend = "auto";
                  port = "http,https";
                  logpath = "/var/log/nginx/access.log";

                  bantime = "2h";
                  maxretry = 5;
                  findtime = 600;
                };

                filter.Definition = {
                  datepattern = [
                    ''^[^"]* \[({DATE})\] "''
                    "{^LN-BEG}"
                  ];

                  failregex = [
                    ''^<HOST> - [^"]+ \[\] "(?:GET|POST|HEAD) /+(?i:wp-|boaform|phpmyadmin|\.env(?:\.|/|\?|\s|")|\.git(?:/|\?|\s|"))''
                    ''^<HOST> - [^"]+ \[\] "(?:GET|POST|HEAD) [^\s?"]+\.(?i:dll|so|cfm|aspx?)(?:\?|\s|")''
                    ''^<HOST> - [^"]+ \[\] "[^"]*\\x[0-9a-fA-F]{2}[^"]*" 400\b''
                  ];
                };
              };
            };
          };
        };
      };
    };
  };
}
