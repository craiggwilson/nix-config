{
  config.substrate.modules.ai.clients = {
    tags = [
      "profile:ai"
    ];
    homeManager =
      {
        config,
        lib,
        ...
      }:
      let
        toolPermission = lib.types.enum [
          "allow"
          "ask"
          "deny"
        ];

        toolPermissionWithSubs = lib.types.either toolPermission (lib.types.attrsOf toolPermission);

        # Base options shared by all item types (agents, commands, rules)
        itemOptions = {
          description = lib.mkOption {
            description = "A description of what this item does.";
            type = lib.types.str;
          };
          prompt = lib.mkOption {
            description = "Path to the markdown file containing the prompt.";
            type = lib.types.path;
          };
        };

        agentType = lib.types.submodule {
          options = itemOptions // {
            color = lib.mkOption {
              description = "Hex color for the agent (with #, e.g. \"#89b4fa\"). Sourced from the active theme.";
              type = lib.types.str;
            };
            mode = lib.mkOption {
              description = "The mode of the agent, primary or subagent";
              type = lib.types.str;
              default = "subagent";
            };
            model = lib.mkOption {
              description = "The model to use for this agent.";
              type = lib.types.str;
              default = "";
            };
            temperature = lib.mkOption {
              description = "Model temperature controlling response creativity/determinism.";
              type = lib.types.float;
            };
            tools = lib.mkOption {
              description = "Tools with their permission levels. Key is tool name, value is permission.";
              type = lib.types.attrsOf toolPermission;
              default = { };
            };
          };
        };

        commandType = lib.types.submodule {
          options = itemOptions // {
            argumentHint = lib.mkOption {
              description = "Hint shown to the user describing expected arguments for this command.";
              type = lib.types.str;
            };
          };
        };

        ruleType = lib.types.submodule {
          options = itemOptions // {
            loadMode = lib.mkOption {
              description = "Controls when the rule is loaded: always (every prompt) or auto (agent-requested when relevant).";
              type = lib.types.enum [
                "always"
                "auto"
              ];
            };
          };
        };

        taskType = lib.types.submodule {
          options = {
            after = lib.mkOption {
              description = ''
                Names of other tasks this task must wait for: the task's service
                is ordered after theirs (systemd `After=`), so it starts only
                once they finish. Use for tasks that consume another's output.
              '';
              type = lib.types.listOf lib.types.str;
              default = [ ];
            };
            agent = lib.mkOption {
              description = "Named agent to run the task. Defaults to the harness's default agent.";
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            autoApprove = lib.mkOption {
              description = "Auto-approve permissions not explicitly denied. Required for unattended runs, since an \"ask\" permission would block forever.";
              type = lib.types.bool;
              default = true;
            };
            continueSession = lib.mkOption {
              description = "Continue the previous session so recurring runs build on prior state.";
              type = lib.types.bool;
              default = false;
            };
            description = lib.mkOption {
              description = "A description of what this task does.";
              type = lib.types.str;
            };
            environment = lib.mkOption {
              description = ''
                Extra environment variables exported before the task runs, as
                shell `export KEY="VALUE"` lines. Values are written verbatim, so
                they may reference secrets injected by `secretsScope` at runtime
                (e.g. `GH_TOKEN = "$GITHUB_API_TOKEN"`).
              '';
              type = lib.types.attrsOf lib.types.str;
              default = { };
            };
            model = lib.mkOption {
              description = "Model alias to use for this task. Defaults to the harness's default model.";
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            packages = lib.mkOption {
              description = "Extra packages placed on the task's PATH (e.g. CLIs the agent shells out to).";
              type = lib.types.listOf lib.types.package;
              default = [ ];
            };
            prompt = lib.mkOption {
              description = "Path to the markdown file containing the task prompt.";
              type = lib.types.path;
            };
            schedule = lib.mkOption {
              description = "systemd OnCalendar specification, e.g. \"daily\" or \"Mon *-*-* 09:00:00\".";
              type = lib.types.str;
            };
            secretsScope = lib.mkOption {
              description = ''
                secretspec scope wrapped around the task. When set, the scope's
                secrets are resolved and injected into the task's environment at
                exec time (via `wrap.package`); the scope must be declared in
                `secretspec.scopes`.
              '';
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            timeout = lib.mkOption {
              description = "Maximum runtime of a single task invocation, as a systemd time span.";
              type = lib.types.str;
              default = "1h";
            };
            workingDirectory = lib.mkOption {
              description = "Directory the task runs in. \"~\" expands to the user's home directory.";
              type = lib.types.str;
              default = "~";
            };
          };
        };

        # A header whose value cannot be a Nix string: baking the value in would
        # put it in the world-readable store.
        #
        # This records *that* a header needs a secret, not how to spell it.
        # Each client renders it its own way -- OpenCode substitutes {env:NAME}
        # from its own environment, for instance -- so no encoding lives here.
        secretHeaderType = lib.types.submodule {
          options = {
            secret = lib.mkOption {
              description = "Name of the `secretspec` entry holding the header value.";
              type = lib.types.str;
            };

            prefix = lib.mkOption {
              description = "Literal text placed before the secret, such as `\"Bearer \"`.";
              type = lib.types.str;
              default = "";
            };
          };
        };

        mcpServerSecretNames =
          server:
          if server ? http then
            lib.foldl' (acc: value: if builtins.isString value then acc else acc ++ [ value.secret ]) [ ] (
              builtins.attrValues server.http.headers
            )
          else
            [ ];

        mcpServerType = lib.types.attrTag {
          stdio = lib.mkOption {
            description = "A stdio-based MCP server that communicates via stdin/stdout.";
            type = lib.types.submodule {
              options = {
                command = lib.mkOption {
                  description = "The command to run.";
                  type = lib.types.str;
                };
                args = lib.mkOption {
                  description = "The arguments to pass to the command.";
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
              };
            };
          };
          http = lib.mkOption {
            description = "An HTTP-based MCP server that communicates over HTTP.";
            type = lib.types.submodule {
              options = {
                url = lib.mkOption {
                  description = "The URL of the MCP server.";
                  type = lib.types.str;
                };
                headers = lib.mkOption {
                  description = ''
                    HTTP headers to include in requests. A value is either a
                    literal string or `{ secret = "NAME"; prefix = "..."; }`
                    naming a `secretspec` entry, for a header that carries a
                    secret.
                  '';
                  type = lib.types.attrsOf (lib.types.either lib.types.str secretHeaderType);
                  default = { };
                };
                oauth = lib.mkOption {
                  description = "OAuth settings for the MCP server; false disables OAuth for header-authenticated servers.";
                  type = lib.types.nullOr (
                    lib.types.either lib.types.bool (
                      lib.types.submodule {
                        options = {
                          clients = lib.mkOption {
                            description = "OAuth client settings keyed by consuming harness.";
                            type = lib.types.attrsOf (
                              lib.types.submodule {
                                options = {
                                  callbackPort = lib.mkOption {
                                    type = lib.types.nullOr lib.types.port;
                                    default = null;
                                  };
                                  clientId = lib.mkOption {
                                    type = lib.types.nullOr lib.types.str;
                                    default = null;
                                  };
                                  redirectUri = lib.mkOption {
                                    type = lib.types.nullOr lib.types.str;
                                    default = null;
                                  };
                                };
                              }
                            );
                            default = { };
                          };
                          discoveryUrl = lib.mkOption {
                            type = lib.types.nullOr lib.types.str;
                            default = null;
                          };
                          scopes = lib.mkOption {
                            type = lib.types.listOf lib.types.str;
                            default = [ ];
                          };
                        };
                      }
                    )
                  );
                  default = null;
                };
              };
            };
          };
        };

        # Lint a skill directory against the portable Agent Skills rules;
        # returns a list of human-readable problems (empty when valid).
        # Harnesses derive skill IDs from the directory name (the attrset key
        # in hdwlinux.ai.clients.skills), so a nested SKILL.md mints a phantom
        # ID — how git, jujutsu, and slack once collapsed onto a single
        # "skill" ID.
        # shortcut: frontmatter is parsed line-by-line (first `name:` /
        # `description:` occurrence); upgrade to a YAML parser if folded or
        # multi-line descriptions ever show up.
        lintSkill =
          name: path:
          let
            # Every file under dir, recursively.
            listFiles =
              dir:
              let
                entries = builtins.readDir dir;
              in
              builtins.concatMap (
                entry:
                let
                  entryPath = "${dir}/${entry}";
                in
                if entries.${entry} == "directory" then listFiles entryPath else [ entryPath ]
              ) (builtins.attrNames entries);

            skillMds = lib.filter (f: lib.hasSuffix "/SKILL.md" f) (listFiles path);
            skillMd = "${path}/SKILL.md";
            topExists = builtins.pathExists skillMd;

            # Text between the first pair of `---` frontmatter delimiters.
            frontmatter =
              text:
              let
                parts = lib.splitString "---" text;
              in
              if lib.length parts >= 2 then lib.elemAt parts 1 else "";

            fieldValue =
              key: fm:
              let
                matches = lib.filter (line: lib.hasPrefix "${key}: " line) (lib.splitString "\n" fm);
              in
              if matches == [ ] then "" else lib.removePrefix "${key}: " (lib.head matches);

            fm = frontmatter (if topExists then builtins.readFile skillMd else "");
            skillName = fieldValue "name" fm;
            description = fieldValue "description" fm;
          in
          (lib.optionals (!topExists) [ "${name}: missing SKILL.md" ])
          ++ (lib.optionals (topExists && lib.length skillMds > 1) [
            "${name}: ${toString (lib.length skillMds)} SKILL.md files found — keep exactly one at the top level; nested ones mint phantom skill IDs"
          ])
          ++ (lib.optionals (topExists && skillName != name) [
            "${name}: frontmatter name '${skillName}' does not match the skill directory '${name}'"
          ])
          ++ (lib.optionals (topExists && lib.match "^[a-z0-9]+(-[a-z0-9]+)*$" skillName == null) [
            "${name}: skill name '${skillName}' is not kebab-case (^[a-z0-9]+(-[a-z0-9]+)*$)"
          ])
          ++ (lib.optionals
            (topExists && (builtins.stringLength skillName < 1 || builtins.stringLength skillName > 64))
            [
              "${name}: skill name is ${toString (builtins.stringLength skillName)} characters (limit 1-64)"
            ]
          )
          ++ (lib.optionals (topExists && description == "") [ "${name}: missing description" ])
          ++ (lib.optionals (topExists && builtins.stringLength description > 1024) [
            "${name}: description is ${toString (builtins.stringLength description)} characters (limit 1024)"
          ]);

        # Throw on lint problems so every evaluation that renders the skills
        # fails — assertions on home-manager configs embedded in NixOS are not
        # enforced by system builds (verified: a nested SKILL.md passed the
        # toplevel build), so the gate lives in the render path itself.
        lintedSkillSource =
          name: path:
          let
            problems = lintSkill name path;
          in
          if problems == [ ] then
            path
          else
            throw ("Skill lint failed:\n- " + lib.concatStringsSep "\n- " problems);
      in
      {
        options.hdwlinux.ai.clients = {
          agents = lib.mkOption {
            description = "Agent (subagent) definitions for AI assistants.";
            type = lib.types.attrsOf agentType;
            default = { };
          };

          commands = lib.mkOption {
            description = "Command definitions for AI assistants.";
            type = lib.types.attrsOf commandType;
            default = { };
          };

          mcpServers = lib.mkOption {
            description = "MCP servers to configure for AI assistants.";
            type = lib.types.attrsOf mcpServerType;
            default = { };
          };

          mcpServersSecretNames = lib.mkOption {
            description = ''
              Every `secretspec` entry referenced by any MCP server's headers. A
              client uses this to request the secrets it needs in its own
              environment, however it chooses to consume them.
            '';
            type = lib.types.listOf lib.types.str;
            readOnly = true;
            default = lib.unique (
              lib.concatMap mcpServerSecretNames (lib.attrValues config.hdwlinux.ai.clients.mcpServers)
            );
          };

          mcpServersWithoutSecrets = lib.mkOption {
            description = ''
              The MCP servers whose headers carry no secret. A client with no way
              to supply one takes this subset, so a server it cannot authenticate
              to is left out instead of breaking evaluation.
            '';
            type = lib.types.attrsOf mcpServerType;
            readOnly = true;
            default = lib.filterAttrs (
              _: server: mcpServerSecretNames server == [ ]
            ) config.hdwlinux.ai.clients.mcpServers;
          };

          rules = lib.mkOption {
            description = "Rule definitions for AI assistants.";
            type = lib.types.attrsOf ruleType;
            default = { };
          };

          skills = lib.mkOption {
            description = "Skill definitions (directories containing multiple files).";
            type = lib.types.attrsOf lib.types.path;
            default = { };
          };

          tasks = lib.mkOption {
            description = ''
              Scheduled agent tasks. Definitions are harness-agnostic; the enabled
              harness module (e.g. opencode) renders each task into a systemd user
              service and timer.
            '';
            type = lib.types.attrsOf taskType;
            default = { };
          };

          tools = lib.mkOption {
            description = ''
              Global tool permissions. Key is tool name, value is either:
              - A simple permission: "allow", "ask", or "deny"
              - An attrset of command patterns to permissions for fine-grained control
              Example: { bash = { "git log *" = "allow"; "rm *" = "deny"; }; read = "allow"; }
            '';
            type = lib.types.attrsOf toolPermissionWithSubs;
            default = { };
          };
        };

        # Map hdwlinux MCP server definitions to programs.mcp.servers so that any
        # program with enableMcpIntegration can pick them up automatically.
        #
        # programs.mcp.servers carries literal strings only, so a server needing a
        # secret is left out. Clients that can supply one -- OpenCode and Claude
        # Code, for two -- read hdwlinux.ai.clients.mcpServers directly.
        # MCP servers carry their own secret references (secretHeaderType);
        # the harness modules aggregate them (plus provider keys) into the
        # scope their launcher wrapper resolves.
        config.programs.mcp = {
          enable = true;
          servers = lib.mapAttrs (
            _: server:
            if server ? stdio then
              {
                command = server.stdio.command;
                args = server.stdio.args;
              }
            else
              {
                url = server.http.url;
                headers = server.http.headers;
              }
          ) config.hdwlinux.ai.clients.mcpServersWithoutSecrets;
        };

        # Render skills to ~/.agents/skills, the cross-harness Agent Skills
        # location (agentskills.io): OpenCode discovers it as a global
        # compatibility source, and Codex and Pi read it natively, so skills
        # need no per-harness adapter. Harnesses that keep their own directory
        # (Claude Code reads ~/.claude/skills) can symlink it.
        config.home.file = lib.mapAttrs' (
          name: path:
          lib.nameValuePair ".agents/skills/${name}" {
            source = lintedSkillSource name path;
            recursive = true;
          }
        ) config.hdwlinux.ai.clients.skills;

        config.hdwlinux.ai.clients.tools = {
          bash = {
            "*" = "allow";

            "git *" = "deny";
            "reboot *" = "deny";
            "rm -rf *" = "deny";
            "secretspec *" = "deny";
            "shutdown *" = "deny";
            "su *" = "deny";
            "sudo *" = "deny";
            "ssh *.10gen.cc" = "deny";

            "aws *" = "ask";
            "az *" = "ask";
            "gcloud *" = "ask";
            "jj git push" = "ask";
            "jj git push *" = "ask";
            "kubectl *" = "ask";
            "op *" = "ask";
            "ssh *" = "ask";
            "terraform apply *" = "ask";
          };
          edit = {
            "*" = "allow";

            "**/.env" = "deny";
            "**/.env.*" = "deny";

            "**/secrets/**" = "ask";
          };
          external_directory = {
            "*" = "ask";
            # Skills render to ~/.agents/skills; reading their supporting
            # files must not prompt.
            "~/.agents/*" = "allow";
            "~/.cargo/*" = "allow";
            "~/.config/opencode/*" = "allow";
            "~/.local/share/opencode/worktree/*" = "allow";
            "~/Projects/*" = "allow";
            "/nix/store/*" = "allow";
            "/tmp/*" = "allow";
          };
          glob = "allow";
          grep = "allow";
          list = "allow";
          question = "allow";
          read = {
            "*" = "allow";
            # Environment files
            "./.env" = "deny";
            "./.env.*" = "deny";
            "**/.env" = "deny";
            "**/.env.*" = "deny";
            # Credential and key files
            "**/*.jks" = "deny";
            "**/*.key" = "deny";
            "**/*.keystore" = "deny";
            "**/*.p12" = "deny";
            "**/*.pem" = "deny";
            "**/*.pfx" = "deny";
            # Sensitive config directories
            "~/.aws/*" = "deny";
            "~/.config/gcloud/*" = "deny";
            "~/.git-credentials" = "deny";
            "~/.kanopy/**" = "deny";
            "~/.kube/*" = "deny";
            "~/.ssh/*" = "deny";
            # Infrastructure state
            "**/terraform.tfstate" = "deny";
            "**/terraform.tfstate.backup" = "deny";
            # Secrets directories require confirmation
            "./secrets/**" = "ask";
            "**/secrets/**" = "ask";
            "./secretspec/**" = "ask";
            "**/secretspec/**" = "ask";
          };
          skill = "allow";
          task = "allow";
          todoread = "allow";
          todowrite = "allow";
          webfetch = "allow";
          websearch = "allow";
          write = {
            "*" = "allow";
            # Environment files
            "./.env*" = "deny";
            "**/.env*" = "deny";
            # Credential and key files
            "**/*.key" = "deny";
            "**/*.p12" = "deny";
            "**/*.pem" = "deny";
            # Sensitive config directories
            "~/.kanopy/**" = "deny";
            "~/.ssh/*" = "deny";
            # Infrastructure state
            "**/terraform.tfstate" = "deny";
            "**/terraform.tfstate.backup" = "deny";
            # Secrets directories require confirmation
            "./secrets/**" = "ask";
            "**/secrets/**" = "ask";
          };
        };
      };
  };
}
