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
            assertion = config.security.acme.certs."${cfg.domain.base}" != {};
          }
          {
            assertion = lib.elem "*.${cfg.domain.base}" config.security.acme.certs."${cfg.domain.base}".extraDomainNames;
          }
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
              restartUnits = ["postfix.service"];
            };
          };
        };

        services = {
          postfix = {
            enable = true;
            settings = {
              main = {
                mydomain = cfg.domain.base;
                myhostname = "${cfg.domain}";
                myorigin = "$mydomain";

                relayhost = ["[smtp.gmail.com]:587"];
                mydestination = ["$myhostname" "localhost"];
                local_transport = "error:5.1.1 Local mail delivery is disabled";

                inet_interfaces = "loopback-only";
                mynetworks = ["127.0.0.0/8" "[::1]/128"];
                smtpd_relay_restrictions = ["permit_mynetworks" "reject"];
                smtpd_forbid_bare_newline_exclusions = [];
                smtpd_hide_client_session = true;

                smtpd_tls_security_level = "encrypt";
                smtpd_tls_mandatory_protocols = ">=TLSv1.2";
                smtpd_tls_mandatory_ciphers = "high";
                smtpd_tls_mandatory_exclude_ciphers = "aNULL";
                smtpd_tls_chain_files = [
                  "${config.security.acme.certs.${cfg.domain.base}.directory}/full.pem"
                ];

                smtp_tls_security_level = "secure";
                smtp_tls_mandatory_protocols = ">=TLSv1.2";
                smtp_tls_mandatory_ciphers = "high";
                smtp_tls_secure_cert_match = "nexthop";
                tls_required_enable = false;
                requiretls_enable = false;

                smtp_sasl_auth_enable = true;
                smtp_sasl_tls_verified_security_options = "noanonymous";
                smtp_sasl_password_maps =
                  "texthash:${config.sops.secrets."services/postfix/sasl_passwd".path}";

                authorized_flush_users = ["root"];
                authorized_mailq_users = ["root"];
                authorized_submit_users = ["root"];
                notify_classes = [];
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
                    oifname "lo" tcp dport 25 meta skuid { ${lib.concatMapStringsSep ", " toString allowedUids} } accept
                    oifname "lo" tcp dport 25 reject with tcp reset
                  }

                  chain input {
                    type filter hook input priority filter; policy accept;
                    iifname != "lo" tcp dport 25 drop
                  }
                '';
              };
            };
          };
        };

        systemd = {
          services = {
            postfix = {
              after = ["nftables.service" "acme-${cfg.domain.base}.service"];
              bindsTo = ["nftables.service"];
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
