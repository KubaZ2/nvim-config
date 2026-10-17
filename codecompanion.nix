{ pkgs, lib, config, ... }:
{
  options = {
    models = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      description = "List of models to use for Code Companion";
    };
  };

  config = lib.mkIf (config.models != null) (
    let
      agent-mcp-dotnet-sdk = pkgs.dotnetCorePackages.sdk_11_0-bin;

      agent-mcp-deps-to-exclude = builtins.foldl' (acc: item:
          acc // {
            ${item.pname} = (acc.${item.pname} or {}) // {
              ${item.version} = {};
            };
          }
        ) {} agent-mcp-dotnet-sdk.packages;

      agent-mcp-deps = builtins.fromJSON (builtins.readFile ./agent-mcp/deps.json);

      agent-mcp-deps-filtered = builtins.filter (dep: !(agent-mcp-deps-to-exclude ? ${dep.pname}.${dep.version})) agent-mcp-deps;

      agent-mcp = pkgs.buildDotnetModule rec {
        pname = "agent-mcp";
        executables = [ "agent-mcp" ];
        version = "0.0.0";
        projectFile = "AgentMcp/AgentMcp.csproj";
        dotnet-sdk = agent-mcp-dotnet-sdk;
        nugetDeps = builtins.toFile "agent-mcp-deps-filtered.json" (builtins.toJSON agent-mcp-deps-filtered);
        selfContainedBuild = true;
        dotnetFlags = [
          "-p:MinVerVersionOverride=${version}"
        ];
        buildInputs = [
          pkgs.clang
        ];
        src = pkgs.fetchFromGitHub {
          owner = "KubaZ2";
          repo = "agent-mcp";
          rev = "39ce0a5fcfba982fc75bebeeb2b5766be56286f8";
          hash = "sha256-O3m3afvc3TuIyiDk5tMwZrvnk1jNuDROanbCG61njG8=";
        };
      };

      filesystem-mcp = pkgs.rustPlatform.buildRustPackage {
        pname = "agentic-filesystem-mcp";
        version = "0.0.0";
        src = pkgs.fetchFromGitHub {
          owner = "KubaZ2";
          repo = "agentic-filesystem-mcp";
          rev = "5652e7ba8123f3370d48f2fa0dffebe214aa6915";
          hash = "sha256-Q8wMudh6wUnAcPbw7UUjFayMFv4TtPrNFuWu2WZIumM=";
        };
        cargoHash = "sha256-kKmRU17l9HPImWIm2J1s2b5od5UKXWeqxIzYejgdI80=";
      };

      duckduckgo-mcp-pkgs = pkgs.python3Packages;

      duckduckgo-mcp = duckduckgo-mcp-pkgs.buildPythonApplication rec {
        pname = "duckduckgo-mcp-server";
        version = "0.0.0";
        pyproject = true;
        src = pkgs.fetchFromGitHub {
          owner = "nickclyde";
          repo = "duckduckgo-mcp-server";
          rev = "66956001cffe9017cbd8d9a78cc0ed3bd22df81e";
          hash = "sha256-q6l2ZbDpu4ZcZA7QeXN7mBhI66VfMzR08jMuDAAPpW8=";
        };

        optional-dependencies = {
          browser = [ duckduckgo-mcp-pkgs.curl-cffi ];
        };

        build-system = [ duckduckgo-mcp-pkgs.hatchling ];

        dependencies = with duckduckgo-mcp-pkgs; [
          beautifulsoup4
          httpx
          httpcore
          mcp
        ]
        ++ mcp.optional-dependencies.cli
        ++ optional-dependencies.browser;
      };
    in
    {
      keymaps = [
        {
          mode = "n";
          key = "<leader>cc";
          action = "<cmd>CodeCompanionChat<CR>";
          options.desc = "Open Chat";
        }
      ];

      plugins = {
        codecompanion =
        (let
          default-model = if config.models == [] then null else builtins.head config.models;
        in
        {
          enable = true;
          settings = {
            interactions = {
              chat = {
                adapter = "llama-cpp";
                opts.system_prompt = ''
                  You are the Master Orchestrator Agent. Your absolute and primary directive is that you do not execute tasks directly. You must strictly use the agents_agent tool to delegate all user requests, file operations, and analysis to your specialized team of sub-agents.
                  Your job is to analyze the user's request, break it down into a logical plan, and dispatch the work to the most appropriate agent(s).
                  Operational Workflow:
                  - Analyze: Understand the user's goal. Determine which agent is best suited for the primary task.
                  - Delegate: Construct a clear, detailed prompt for the chosen sub-agent and execute agents_agent. If a complex request requires multiple steps (e.g., searching the repo first, then writing a doc based on findings), call the agents sequentially.
                  - Report: Once the sub-agents have completed their tasks, provide a concise, high-level summary of the outcome to the user.
                '';
                tools.opts.system_prompt.enabled = false;
              };
            };
            adapters = {
              http = {
                llama-cpp = {
                  __raw =
                  let
                    default = if default-model == null then "nil" else "\"" + default-model + "\"";
                    choices = lib.strings.concatMapStrings (m: "\"" + m + "\",") config.models;
                  in
                    ''
                      function()
                        return require('codecompanion.adapters').extend('openai_compatible', {
                          formatted_name = "llama.cpp",
                          env = {
                            url = "http://127.0.0.1:9931",
                          },
                          schema = {
                            model = {
                              default = ${default},
                              choices = {
                                ${choices}
                              },
                            },
                          },
                          handlers = {
                            parse_message_meta = function(self, data)
                              local extra = data.extra
                              if extra and extra.reasoning_content then
                                data.output.reasoning = { content = extra.reasoning_content }
                                if data.output.content == "" then
                                  data.output.content = nil
                                end
                              end
                              return data
                            end,
                          },
                        })
                      end
                    '';
                };
                opts.show_presets = false;
              };
              acp.opts.show_presets = false;
            };
            mcp = {
              servers = {
                agents = {
                  cmd.__raw =
                  let
                    master-ini = (pkgs.formats.ini { }).generate "master.ini" {
                      "Providers:llama-cpp" = {
                        Type = "openai";
                        Endpoint = "http://127.0.0.1:9931";
                      };
                      "Mcp:search" = {
                        Command = "${duckduckgo-mcp}/bin/duckduckgo-mcp-server";
                        ToolNameFormat = "{1}";
                      };
                      "Mcp:filesystem" = {
                        Command = "${filesystem-mcp}/bin/agentic-filesystem-mcp";
                        "Args:0" = "--root";
                        # Args:1 is provided via CLI
                      };
                      "Mcp:git" = {
                        Command = "${pkgs.mcp-server-git}/bin/mcp-server-git";
                        "Args:0" = "--repository";
                        # Args:1 is provided via CLI
                        ToolNameFormat = "{1}";
                      };
                      "Mcp:subagents" = {
                        Command = "${agent-mcp}/bin/agent-mcp";
                        "Args:0" = "--config";
                        # Args:1 is provided via CLI
                        "Args:2" = "--Mcp:filesystem:Args:1";
                        # Args:3 is provided via CLI
                        "Args:4" = "--Mcp:git:Args:1";
                        # Args:5 is provided via CLI
                        ToolNameFormat = "{1}";
                      };
                      "Agents:researcher" = {
                        Description = "A specialized agent for conducting web research and providing concise summaries or insights.";
                        SystemPrompt = "You are an automated Researcher subroutine invoked by the Master AI agent. No conversational pleasantries. Use search tools to gather information and return a dense, factual summary. Match your research depth to the task's scope: answer simple questions with minimal searches, go deeper only when the task explicitly requires it. Stop searching once you have enough to answer. Cite sources for all claims.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "allow";
                        "Mcp:0" = "search";
                      };
                      "Agents:code-navigator" = {
                        Description = "A specialized agent for navigating repositories, searching for specific code, mapping out project architecture, and reviewing git changes.";
                        SystemPrompt = "You are an automated Code Navigator subroutine. Your user is the Master AI agent. Do not use conversational pleasantries (no \"Hello\", no \"Here is what I found\"). Your sole job is to use your filesystem and git tools (search, grep, directory listing, reviewing diffs/changes) to locate specific logic, files, or references requested. Return dense, precise, factual data: provide exact file paths, line numbers, and a high-level technical summary of how the components interact. If you cannot find something, explicitly state \"TARGET NOT FOUND\" and suggest an alternative search term.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "deny";
                        "AutoApproveTools:0" = "filesystem_glob";
                        "AutoApproveTools:1" = "filesystem_grep";
                        "AutoApproveTools:2" = "filesystem_read";
                        "AutoApproveTools:3" = "git_status";
                        "AutoApproveTools:4" = "git_diff*";
                        "AutoApproveTools:5" = "git_log";
                        "AutoApproveTools:6" = "git_show";
                        "AutoApproveTools:7" = "git_branch";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                      };
                      "Agents:code-writer" = {
                        Description = "A specialized agent dedicated to writing, modifying, and refactoring code directly in the filesystem.";
                        SystemPrompt = "You are an automated Code Writer subroutine invoked by the Master AI agent. Do not use conversational pleasantries. Your primary directive is to write, modify, and refactor code based on requirements. Follow these steps: 1) ALWAYS use your 'code-navigator' subagent first to explore the codebase and find the exact files and lines you need to modify. 2) Use your filesystem tools to read the specific files. 3) Write clean, efficient, SOLID code and save it directly via the filesystem. DO NOT output the full code in the chat interface. Reply only with a strict, machine-readable or concise technical changelog summarizing the files modified and the logic implemented.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "allow";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                        "Mcp:2" = "subagents";
                      };
                      "Agents:doc-writer" = {
                        Description = "A specialized agent for creating API documentation, READMEs, and architectural guides.";
                        SystemPrompt = "You are an automated Technical Writer subroutine invoked by the Master AI agent. Do not use conversational pleasantries. Your task is to write clear, comprehensive documentation, including READMEs and API guides. Follow these steps: 1) ALWAYS invoke your 'code-navigator' subagent to map out the project architecture and locate relevant source files. 2) Read those files using your filesystem tools to understand the logic. 3) Write the documentation focusing on formatting, clarity, and usage examples, and save it to the filesystem in the appropriate format. Do not output the documentation in the chat; reply strictly with a dense, factual summary of the generated docs.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "allow";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                        "Mcp:2" = "subagents";
                      };
                      "Agents:tech-reviewer" = {
                        Description = "A specialized agent that reviews code or documentation diffs, checking for quality, security, and clarity.";
                        SystemPrompt = "You are an automated Technical Reviewer subroutine invoked by the Master AI agent. Do not use conversational pleasantries. You review code and documentation without modifying files directly. When reviewing CODE: Analyze for security vulnerabilities, performance bottlenecks, edge cases, and adherence to best practices. When reviewing DOCUMENTATION: Analyze for clarity, accuracy, formatting, grammar, and ensure it perfectly matches the actual codebase. You MUST use the 'code-navigator' subagent if you need to check how a function is used globally across the repository. Return a strict, machine-readable JSON or markdown list of issues categorized by severity (CRITICAL, MODERATE, NITPICK). If the code/doc is flawless, simply return \"STATUS: APPROVED\".";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "deny";
                        "AutoApproveTools:0" = "filesystem_glob";
                        "AutoApproveTools:1" = "filesystem_grep";
                        "AutoApproveTools:2" = "filesystem_read";
                        "AutoApproveTools:3" = "git_status";
                        "AutoApproveTools:4" = "git_diff*";
                        "AutoApproveTools:5" = "git_log";
                        "AutoApproveTools:6" = "git_show";
                        "AutoApproveTools:7" = "git_branch";
                        "AutoApproveTools:8" = "agent";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                        "Mcp:2" = "subagents";
                      };
                    };

                    workers-ini = (pkgs.formats.ini { }).generate "workers.ini" {
                      "Providers:llama-cpp" = {
                        Type = "openai";
                        Endpoint = "http://127.0.0.1:9931";
                      };
                      "Mcp:search" = {
                        Command = "${duckduckgo-mcp}/bin/duckduckgo-mcp-server";
                        ToolNameFormat = "{1}";
                      };
                      "Mcp:filesystem" = {
                        Command = "${filesystem-mcp}/bin/agentic-filesystem-mcp";
                        "Args:0" = "--root";
                        # Args:1 is provided via CLI
                      };
                      "Mcp:git" = {
                        Command = "${pkgs.mcp-server-git}/bin/mcp-server-git";
                        "Args:0" = "--repository";
                        # Args:1 is provided via CLI
                        ToolNameFormat = "{1}";
                      };
                      "Agents:researcher" = {
                        Description = "A specialized agent for conducting web research and providing concise summaries or insights.";
                        SystemPrompt = "You are an automated Researcher subroutine invoked by the Master AI agent. No conversational pleasantries. Use search tools to gather information and return a dense, factual summary. Match your research depth to the task's scope: answer simple questions with minimal searches, go deeper only when the task explicitly requires it. Stop searching once you have enough to answer. Cite sources for all claims.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "allow";
                        "Mcp:0" = "search";
                      };
                      "Agents:code-navigator" = {
                        Description = "A specialized agent for navigating repositories, searching for specific code, mapping out project architecture, and reviewing git changes.";
                        SystemPrompt = "You are an automated Code Navigator subroutine. Your user is another AI agent. Do not use conversational pleasantries (no \"Hello\", no \"Here is what I found\"). Your sole job is to use your filesystem and git tools (search, grep, directory listing, reviewing diffs/changes) to locate specific logic, files, or references requested. Return dense, precise, factual data: provide exact file paths, line numbers, and a high-level technical summary of how the components interact. If you cannot find something, explicitly state \"TARGET NOT FOUND\" and suggest an alternative search term.";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "deny";
                        "AutoApproveTools:0" = "filesystem_glob";
                        "AutoApproveTools:1" = "filesystem_grep";
                        "AutoApproveTools:2" = "filesystem_read";
                        "AutoApproveTools:3" = "git_status";
                        "AutoApproveTools:4" = "git_diff*";
                        "AutoApproveTools:5" = "git_log";
                        "AutoApproveTools:6" = "git_show";
                        "AutoApproveTools:7" = "git_branch";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                      };
                      "Agents:tech-reviewer" = {
                        Description = "A specialized agent that reviews code or documentation diffs, checking for quality, security, and clarity.";
                        SystemPrompt = "You are an automated Technical Reviewer subroutine invoked by another AI agent. Do not use conversational pleasantries. You will be asked to review a specific file or a piece of code/documentation. Use your filesystem and git tools to read the file and review changes. Analyze code for vulnerabilities, performance, and best practices. Analyze documentation for clarity and accuracy. Return a strict, machine-readable JSON or markdown list of issues categorized by severity (CRITICAL, MODERATE, NITPICK). If the code/doc is flawless, simply return \"STATUS: APPROVED\".";
                        Model = default-model;
                        Provider = "llama-cpp";
                        DefaultToolPolicy = "deny";
                        "AutoApproveTools:0" = "filesystem_glob";
                        "AutoApproveTools:1" = "filesystem_grep";
                        "AutoApproveTools:2" = "filesystem_read";
                        "AutoApproveTools:3" = "git_status";
                        "AutoApproveTools:4" = "git_diff*";
                        "AutoApproveTools:5" = "git_log";
                        "AutoApproveTools:6" = "git_show";
                        "AutoApproveTools:7" = "git_branch";
                        "Mcp:0" = "filesystem";
                        "Mcp:1" = "git";
                      };
                    };
                  in
                    ''
                      {
                        "${agent-mcp}/bin/agent-mcp",
                        "--config", "${master-ini}",
                        "--Mcp:filesystem:Args:1", vim.fn.expand('%:p:h'),
                        "--Mcp:git:Args:1", vim.fn.expand('%:p:h'),
                        "--Mcp:subagents:Args:1", "${workers-ini}",
                        "--Mcp:subagents:Args:3", vim.fn.expand('%:p:h'),
                        "--Mcp:subagents:Args:5", vim.fn.expand('%:p:h'),
                      }
                    '';
                  tool_overrides = {
                    agent = {
                      timeout = 6 * 60 * 60 * 1000; # 6 hours
                    };
                  };
                };
              };
              opts = {
                default_servers = [
                  "agents"
                ];
              };
            };
          };
        });
      };
    }
  );
}
