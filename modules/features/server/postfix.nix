{root, ...}: {
  flake = {
    nixosModules.postfix = {
      lib,
      config,
      ...
    }: {
      options = {
        features = {
          postfix = {
            domain = lib.mkOption {
              type = lib.types.submodule {
                options = {
                  base = lib.mkOption {
                    type = lib.types.nonEmptyStr;
                  };

                  child = lib.mkOption {
                    type = lib.types.nonEmptyStr;
                    default = "smtp";
                  };
                };
              };

              apply = domain:
                domain
                // {
                  __toString = self: "${self.child}.${self.base}";
                };
            };

            allowedUsers = lib.mkOption {
              type = lib.types.listOf lib.types.nonEmptyStr;
              default = [];
            };
          };
        };
      };

      config = let
        cfg = config.features.postfix;
      in {
        assertions = let
          missingUsers = lib.filter (name: !(config.users.users ? ${name})) cfg.allowedUsers;
          noUid =
            lib.filter (
              name: (config.users.users ? ${name}) && config.users.users.${name}.uid == null
            )
            cfg.allowedUsers;
        in [
          {
            assertion = missingUsers == [];
            message = ''
              References non-existent user(s): ${lib.concatStringsSep ", " missingUsers}.
            '';
          }
          {
            assertion = noUid == [];
            message = ''
              AllowedUsers requires a fixed uid for user(s): ${lib.concatStringsSep ", " noUid}.
            '';
          }
        ];

        sops = {
          secrets = {
            "services/postfix/sasl_passwd" = {
              sopsFile = root + /secrets/services/postfix.yaml;

              owner = config.services.postfix.user;
              group = config.services.postfix.group;
              mode = "0400";

              restartUnits = ["postfix.service"];
            };
          };
        };

        services = {
          postfix = {
            enable = true;
            settings = {
              main = {
                myhostname = "${cfg.domain.base}";
                relayhost = ["[smtp.gmail.com]:587"];
                mydestination = [];

                inet_interfaces = "loopback-only";

                smtpd_tls_mandatory_protocols = ">=TLSv1.2";
                smtpd_tls_security_level = "encrypt";
                smtpd_tls_chain_files = [
                  "${config.security.acme.certs.${cfg.domain.base}.directory}/key.pem"
                  "${config.security.acme.certs.${cfg.domain.base}.directory}/fullchain.pem"
                ];

                smtp_tls_mandatory_protocols = ">=TLSv1.2";
                smtp_tls_security_level = "secure";

                smtp_sasl_auth_enable = "yes";
                smtp_sasl_security_options = "noplaintext, noanonymous";
                smtp_sasl_tls_security_options = "noanonymous";
                smtp_sasl_password_maps =
                  "texthash:${config.sops.secrets."services/postfix/sasl_passwd".path}";

                authorized_submit_users = ["root"];
              };
            };
          };
        };

        networking = {
          hosts = {
            "127.0.0.1" = ["${cfg.domain}"];
            "::1" = ["${cfg.domain}"];
          };

          nftables = {
            enable = true;
            tables = {
              smtp-acl = {
                family = "inet";
                content = let
                  allowedUids = lib.unique ([0] ++ map (name: config.users.users.${name}.uid) cfg.allowedUsers);
                in ''
                  chain output {
                    type filter hook output priority filter; policy accept;
                    oifname "lo" tcp dport 25 ct state new meta skuid != { ${lib.concatMapStringsSep ", " toString allowedUids} } reject with tcp reset
                  }
                '';
              };
            };
          };
        };

        systemd = {
          services = {
            postfix = {
              after = ["acme-finished-${cfg.domain.base}.target"];
            };
          };
        };

        users = {
          users = {
            postfix = {
              extraGroups = [config.security.acme.certs.${cfg.domain.base}.group];
            };
          };
        };

        security = {
          acme = {
            certs = {
              ${cfg.domain.base} = {
                reloadServices = ["postfix.service"];
              };
            };
          };
        };
      };
    };
  };
}
