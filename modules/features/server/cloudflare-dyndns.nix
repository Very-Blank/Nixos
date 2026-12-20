{root, ...}: {
  flake = {
    nixosModules.cloudflare-dyndns = {
      lib,
      config,
      ...
    }: {
      options = {
        features = {
          cloudflare-dyndns = {
            domain = lib.mkOption {
              type = lib.types.singleLineStr;
            };

            acme = {
              email = lib.mkOption {
                type = lib.types.singleLineStr;
              };
            };
          };
        };
      };

      config = let
        cfg = config.features.cloudflare-dyndns;
      in {
        sops.secrets = lib.mkIf config.core.sops.enable {
          "services/cloudflare/token" = {
            sopsFile = root + /secrets/services/cloudflare.yaml;
          };
        };

        security.acme = lib.mkIf ((config.features.nginx.ssl or false) && config.core.sops.enable) {
          acceptTerms = true;
          defaults.email = cfg.acme.email;

          certs.${cfg.domain} = {
            extraDomainNames = ["*.${cfg.domain}"];
            dnsProvider = "cloudflare";
            credentialFiles = {
              "CLOUDFLARE_DNS_API_TOKEN_FILE" = config.sops.secrets."services/cloudflare/token".path;
            };
          };
        };

        services = {
          cloudflare-dyndns = lib.mkIf config.core.sops.enable {
            enable = true;
            apiTokenFile = config.sops.secrets."services/cloudflare/token".path;

            domains = [
              cfg.domain
              "*.${cfg.domain}"
            ];
          };
        };

        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/acme";
                user = "acme";
                group = "acme";
                mode = "0750";
              }
            ];
          };
        };
      };
    };
  };
}
