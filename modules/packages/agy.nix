{self, ...}: {
  perSystem = {
    lib,
    pkgs,
    ...
  }: {
    packages.agy = lib.makeOverridable (module: let
      cfg = self.lib.evalConfig pkgs self.configOptions.agy module;

      settingsFile = pkgs.writeTextFile {
        name = "settings.json";
        text = builtins.toJSON cfg.settings;
        checkPhase = ''
          tmp=$(mktemp -d)
          trap 'rm -rf "$tmp"' EXIT
          HOME="$tmp" ${lib.getExe cfg.package} --settings $target help > /dev/null
        '';
      };

      flags =
        [
          "--settings=${settingsFile}"
          "--model=${cfg.model}"
          "--mode=${cfg.mode}"
        ]
        ++ lib.optional (cfg.effort != null) "--effort=${cfg.effort}"
        ++ lib.optional cfg.sandbox "--sandbox"
        ++ cfg.extraFlags;

      env =
        lib.mapAttrsToList
        (name: value: "--set ${lib.escapeShellArg name} ${lib.escapeShellArg value}")
        cfg.env;

      path =
        lib.optional (cfg.packages != [])
        "--suffix PATH : ${lib.makeBinPath cfg.packages}";
    in (pkgs.symlinkJoin {
      name = "agy";
      paths = [cfg.package];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/agy \
          ${lib.concatStringsSep " \\\n  " ((map (flag: "--add-flag ${lib.escapeShellArg flag}") flags) ++ env ++ path)}
      '';

      meta = {
        mainProgram = "agy";
      };
    })) {};
  };

  flake = {
    userModules.agyPersistent = user: {
      preservation = {
        preserveAt."/persistent" = {
          users.${user} = {
            directories = [
              ".gemini/antigravity-cli"
              ".gemini/config"
            ];
          };
        };
      };
    };

    configOptions.agy = {
      lib,
      pkgs,
      config,
      ...
    }: let
      modelEfforts = {
        "gemini-4-neon" = ["low" "medium" "high" "xhigh"];
        "gemini-4-carbon" = ["low" "medium" "high"];
        "gemini-4-hydrogen" = ["low" "medium" "high" "xhigh"];
        "claude-opus-5-5" = ["low" "medium" "high"];
        "claude-sonnet-5-5" = ["low" "medium" "high"];
        "gemini-pro-orchestrator-neon" = [];
        "gemini-pro-orchestrator" = [];
        "gemini-pro-orchestrator-argon" = [];
      };

      efforts = modelEfforts.${config.model};
    in {
      options = {
        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.antigravity-cli;
          description = "The antigravity-cli package to wrap.";
        };

        model = lib.mkOption {
          type = lib.types.enum (lib.attrNames modelEfforts);
          default = "gemini-4-neon";
          description = "Default model for the CLI session (--model).";
        };

        effort = lib.mkOption {
          type =
            if efforts == []
            then lib.types.enum [null]
            else lib.types.enum efforts;
          default =
            if efforts == []
            then null
            else "medium";
          description = "Default reasoning effort for the CLI session (--effort).";
        };

        mode = lib.mkOption {
          type = lib.types.enum [
            "accept-edits"
            "auto"
            "plan"
          ];
          default = "auto";
          description = "Default agent execution mode for the CLI session (--mode).";
        };

        sandbox = lib.mkEnableOption "Run in a sandbox with terminal restrictions enabled (--sandbox).";

        settings = lib.mkOption {
          type = lib.types.attrsOf lib.types.json;
          default = {};
          example = {
            colorScheme = "tokyo night";
            allowNonWorkspaceAccess = true;
          };
          description = "Settings passed to agy via --settings as a JSON file.";
        };

        packages = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [];
          example = lib.literalExpression "[pkgs.ripgrep pkgs.fd pkgs.jq]";
          description = "Packages appended to PATH in agy's environment.";
        };

        env = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = {};
          example = {
            AGY_CLI_OSC94 = "on";
          };
          description = "Additional environment variables set for agy.";
        };

        extraFlags = lib.mkOption {
          type = lib.types.listOf lib.types.nonEmptyStr;
          default = [];
          description = "Additional command-line flags passed to agy.";
        };
      };

      config = {
        settings = lib.mapAttrs (_: lib.mkDefault) {
          editorMode = "vim";
          vimInsertFirst = true;
        };
      };
    };
  };
}
