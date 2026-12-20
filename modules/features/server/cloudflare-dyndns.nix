{root, ...}: {
  flake = {
    nixosModules.cloudflare-dynds = {
      lib,
      config,
      ...
    }: {
      options = {
        features = {
          cloudflare-dynds = {
            acme = {
              domain = lib.mkOption {
                type = lib.types.singleLineStr;
              };

              email = lib.mkOption {
                type = lib.types.singleLineStr;
              };
            };
          };
        };
      };

      config = let
        cfg = config.cloudflare-dynds;
      in {
        sops.secrets."services/cloudflare/token" = {
          sopsFile = root + secrets/services/cloudflare.yaml;
        };

        security.acme = {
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
          cloudflare-dyndns = {
            enable = true;
            apiTokenFile = config.sops.secrets."services/cloudflare/token".path;

            domains = [
              cfg.domain
              "*.${cfg.domain}"
            ];
          };
        };
      };
    };
  };
}
