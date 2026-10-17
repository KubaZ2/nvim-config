{ pkgs, lib, config, ... }:
{
  options = {
    models = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      description = "List of models to use for Code Companion";
    };
  };

  config =
  let
    neotest-vstest = pkgs.vimUtils.buildVimPlugin {
        name = "neotest-vstest";
        src = pkgs.fetchFromGitHub {
          owner = "Nsidorenco";
          repo = "neotest-vstest";
          rev = "de30c7978937d07e6d29ab7807a00fad1c61120b"; # main
          hash = "sha256-/keFBE17+jjbyLor60CjxwYvcUHfyA/Bod1Lel9dRps=";
        };
        doCheck = false;
      };

    esp32 = pkgs.vimUtils.buildVimPlugin {
      name = "esp32";
      src = pkgs.fetchFromGitHub {
        owner = "Aietes";
        repo = "esp32.nvim";
        rev = "faf978cf47290d624019b4bf5e54a4aa5f1abc67";
        hash = "sha256-vfThlDbcp4r3AExUJQNLnsp/L1JVKFz8XvLpKnLbRt0=";
      };
    };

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
    colorscheme = "sonokai";

    extraPackages = [
      pkgs.fswatch
      pkgs.delve
      pkgs.clang-tools
      pkgs.nodejs
      pkgs.uv
      pkgs.vscode-extensions.vadimcn.vscode-lldb.adapter
      agent-mcp
      filesystem-mcp
      duckduckgo-mcp
      pkgs.mcp-server-git
    ];

    extraPlugins = [
      pkgs.vimPlugins.sonokai
      neotest-vstest
      esp32
    ];

    globals.mapleader = " ";
    globals.maplocalleader = " ";

    globals.neotest_vstest = {
      dap_settings = {
        type = "coreclr";
      };
    };

    autoCmd = [
      {
        event = "FileType";
        pattern = "cs";
        command = "setlocal indentexpr= cindent";
      }
      {
        event = "FileType";
        pattern = "asm";
        command = "setlocal tabstop=8 shiftwidth=8 noexpandtab";
      }
      {
        event = "FileType";
        pattern = [ "c" "cpp" "h" "hpp" "objc" "objcpp" "cuda" ];
        command = "let b:sleuth_automatic = 0 | setlocal tabstop=2 shiftwidth=2 expandtab";
      }
    ];

    opts = {
      number = true;
      relativenumber = true;
      mouse = "a";
      ignorecase = true;
      smartcase = true;
      signcolumn = "yes";
      updatetime = 250;
      timeoutlen = 300;
      splitright = true;
      splitbelow = true;
      list = true;
      listchars = { tab = "» "; trail = "·"; nbsp = "␣"; };
      inccommand = "split";
      cursorline = true;
      scrolloff = 10;
      tabstop = 4;
      shiftwidth = 4;
      expandtab = true;
    };

    diagnostic.settings = {
      virtual_text = true;
    };

    clipboard = {
      register = "unnamedplus";
      providers.wl-copy.enable = true;
    };

    keymaps = [
      {
        mode = "n";
        key = "<Esc>";
        action = "<cmd>nohlsearch<CR>";
        options.desc = "Clear search highlights";
      }
      {
        mode = "n";
        key = "<leader>dd";
        action = "<cmd>lua require('dap').toggle_breakpoint()<CR>";
        options.desc = "Toggle Breakpoint";
      }
      {
        mode = "n";
        key = "<leader>dc";
        action = "<cmd>lua require('dap').set_breakpoint(vim.fn.input('Breakpoint condition: '))<CR>";
        options.desc = "Set Conditional Breakpoint";
      }
      {
        mode = "n";
        key = "<leader>dl";
        action = "<cmd>lua require('dap').set_breakpoint(nil, nil, vim.fn.input('Log point message: '))<CR>";
        options.desc = "Set Log Point Breakpoint";
      }
      {
        mode = "n";
        key = "<leader>dr";
        action = "<cmd>lua require('dap').continue()<CR>";
        options.desc = "Start/Continue Debugging";
      }
      {
        mode = "n";
        key = "<leader>do";
        action = "<cmd>lua require('dap').step_over()<CR>";
        options.desc = "Step Over";
      }
      {
        mode = "n";
        key = "<leader>di";
        action = "<cmd>lua require('dap').step_into()<CR>";
        options.desc = "Step Into";
      }
      {
        mode = "n";
        key = "<leader>du";
        action = "<cmd>lua require('dapui').toggle()<CR>";
        options.desc = "Toggle Debug UI";
      }
      {
        mode = "n";
        key = "<leader>tr";
        action = "<cmd>lua require('neotest').run.run()<CR>";
        options.desc = "Run nearest test";
      }
      {
        mode = "n";
        key = "<leader>td";
        action = "<cmd>lua require('neotest').run.run({strategy = 'dap'})<CR>";
        options.desc = "Debug nearest test";
      }
      {
        mode = "n";
        key = "<leader>tf";
        action = "<cmd>lua require('neotest').run.run(vim.fn.expand('%'))<CR>";
        options.desc = "Run tests in file";
      }
      {
        mode = "n";
        key = "<leader>ts";
        action = "<cmd>lua require('neotest').summary.toggle()<CR>";
        options.desc = "Toggle test summary panel";
      }
      {
        mode = "n";
        key = "<leader>to";
        action = "<cmd>lua require('neotest').output_panel.toggle()<CR>";
        options.desc = "Toggle test output panel";
      }
      {
        mode = "n";
        key = "<leader>ce";
        action = "<cmd>lua require('copilot.suggestion').setup()<CR>";
        options.desc = "Enable Copilot Suggestions";
      }
      {
        mode = "n";
        key = "<leader>cd";
        action = "<cmd>lua require('copilot.suggestion').teardown()<CR>";
        options.desc = "Disable Copilot Suggestions";
      }
      {
        mode = "n";
        key = "<leader>fe";
        action = "<cmd>lua vim.g.disable_autoformat = false<CR>";
        options.desc = "Enable Autoformat on Save";
      }
      {
        mode = "n";
        key = "<leader>fd";
        action = "<cmd>lua vim.g.disable_autoformat = true<CR>";
        options.desc = "Disable Autoformat on Save";
      }
      {
        mode = ["n" "v"];
        key = "<leader>ra";
        action = "<cmd>lua vim.lsp.buf.code_action()<CR>";
        options.desc = "Code Action";
      }
      {
        mode = "n";
        key = "<Tab>";
        action = "<cmd>bnext<CR>";
        options.desc = "Next Buffer";
      }
      {
        mode = "n";
        key = "<S-Tab>";
        action = "<cmd>bprevious<CR>";
        options.desc = "Previous Buffer";
      }
      {
        mode = "n";
        key = "<leader>e";
        action = "<cmd>Neotree toggle<CR>";
        options.desc = "Toggle File Explorer";
      }
    ] ++ lib.optional (config.models != null) {
      mode = "n";
      key = "<leader>cc";
      action = "<cmd>CodeCompanionChat<CR>";
      options.desc = "Open Chat";
    };

    plugins = {
      neo-tree = {
        enable = true;
        settings = {
          close_if_last_window = true;
          enable_git_status = true;
          enable_diagnostics = true;
          log_to_file = false;
        };
      };

      codecompanion = lib.mkIf (config.models != null) {
        enable = true;
        settings = {
          interactions = {
            chat = {
              adapter = "llama-cpp";
              opts.system_prompt = builtins.readFile ./codecompanion/system_prompt.txt;
              tools.opts.system_prompt.enabled = false;
            };
          };
          adapters = {
            http = {
              llama-cpp = {
                __raw =
                let
                  default = if config.models == [] then "nil" else "\"" + builtins.head config.models + "\"";
                  choices = lib.strings.concatMapStrings (m: "\"" + m + "\",") config.models;
                in
                  ''
                    function()
                      return require('codecompanion.adapters').extend('openai_compatible', {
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
                cmd.__raw = ''
                  {
                    "${agent-mcp}/bin/agent-mcp",
                    "--config", "${./agent-mcp/master.ini}",
                    "--Mcp:filesystem:Args:1", vim.fn.expand('%:p:h'),
                    "--Mcp:git:Args:1", vim.fn.expand('%:p:h'),
                    "--Mcp:subagents:Args:1", "${./agent-mcp/workers.ini}",
                    "--Mcp:subagents:Args:3", vim.fn.expand('%:p:h'),
                    "--Mcp:subagents:Args:5", vim.fn.expand('%:p:h'),
                  }
                '';
                tool_overrides = {
                  agent = {
                    timeout = 60 * 60 * 1000; # 1 hour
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
      };

      snacks.enable = true;

      roslyn = {
        enable = true;
        package = pkgs.vimPlugins.roslyn-nvim.overrideAttrs (old: {
          src = pkgs.fetchFromGitHub {
            owner = "seblyng";
            repo = "roslyn.nvim";
            rev = "de9a98d61ed3fd01b5016eea5fe9e32f1a4c7cfb"; # main
            hash = "sha256-dSzC4A0jnetm5rNTy85bilUxcge+ERveSjOZ5p3gg54=";
          };
        });
        settings = {
          filewatching = "roslyn";
        };
      };

      rustaceanvim.enable = true;

      sleuth.enable = true;
      web-devicons.enable = true;
      lualine.enable = true;
      which-key.enable = true;
      gitsigns.enable = true;
      todo-comments.enable = true;
      mini = {
        enable = true;
        modules.pairs = {};
      };

      conform-nvim = {
        enable = true;
        settings.format_on_save = {
          __raw = ''
            function(bufnr)
              if vim.g.disable_autoformat then
                return
              end

              return {
                timeout_ms = 500;
                lsp_fallback = true;
              }
            end
          '';
        };
      };

      lsp = {
        enable = true;
        servers = {
          nixd.enable = true;
          pyright.enable = true;
          ruff.enable = true;
          asm_lsp.enable = true;
          gopls.enable = true;
        };
        keymaps.lspBuf = {
          "gd" = "definition";
          "gD" = "references";
          "K" = "hover";
          "<leader>rn" = "rename";
        };
        inlayHints = true;
      };

      telescope = {
        enable = true;
        keymaps = {
          "<leader><leader>" = { action = "buffers"; options.desc = "Find existing buffers"; };
          "<leader>sf" = { action = "find_files"; options.desc = "Search Files"; };
          "<leader>sg" = { action = "live_grep"; options.desc = "Search by Grep"; };
          "<leader>sd" = { action = "diagnostics"; options.desc = "Search Diagnostics"; };
          "<leader>sk" = { action = "keymaps"; options.desc = "Search Keymaps"; };
        };
      };

      dressing = {
        enable = true;
        settings = {
          select = {
            telescope = {
              layout_config = {
                width = 0.8;
              };
            };
          };
        };
      };

      treesitter = {
        enable = true;
        settings = {
          highlight.enable = true;
          indent.enable = true;
        };
      };

      blink-cmp = {
        enable = true;
        settings = {
          signature.enabled = true;
        };
      };
      dap = {
        enable = true;
        signs = {
          dapBreakpoint = {
            text = "●";
            texthl = "DiagnosticSignError";
          };
        };
      };

      dap-python = {
        enable = true;
      };

      dap-go = {
        enable = true;
      };

      dap-ui = {
        enable = true;
      };

      neotest = {
        enable = true;
        package = pkgs.vimPlugins.neotest.overrideAttrs (old: {
          src = pkgs.fetchFromGitHub {
            owner = "nvim-neotest";
            repo = "neotest";
            rev = "27bf921498043f7ecd821d6db68d05de244bbd02"; # master
            hash = "sha256-BiU0OEN8kTbPbLr0f1ueHXFWwQN8djXlqqInFlV01rM=";
          };
        });
        settings = {
          adapters = [
            { __raw = "require('neotest-vstest')"; }
            { __raw = "require('rustaceanvim.neotest')"; }
          ];
        };
        adapters = {
          python.enable = true;
          go.enable = true;
          ctest = {
            enable = true;
            package = pkgs.vimPlugins.neotest-ctest.overrideAttrs (old: {
              src = pkgs.fetchFromGitHub {
                owner = "orjangj";
                repo = "neotest-ctest";
                rev = "cb3abe936693376df8830dfb0c3706367759b142"; # main
                hash = "sha256-rH1aC8ml3iugFkWdM9uyE9KcK8pQwq1O3Man/5esWKc=";
              };
            });
          };
        };
      };

      copilot-lua = {
        enable = true;
        settings = {
          suggestion = {
            auto_trigger = true;
            keymap = {
              accept = "<C-l>";
            };
          };
          filetypes = {
            __raw = "{ ['*'] = true }";
          };
        };
      };
    };

    extraConfigLuaPre = ''
      vim.g.netcoredbg_path = '${pkgs.netcoredbg}/bin/netcoredbg'
      vim.g.gdb_path = '${pkgs.gdb}/bin/gdb'
    '';
    extraConfigLua = builtins.readFile ./config.lua;
  };
}
