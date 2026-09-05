{ pkgs, ... }:

let
  roslyn-filewatch-src = pkgs.fetchFromGitHub {
    owner = "khoido2003";
    repo = "roslyn-filewatch.nvim";
    rev = "e028a3b00f9898f718f963896413bcf54f711d1b";
    hash = "sha256-ayNOsSKipk452UAwutsNHh5APuco9lzrvHbiNg4t8cQ=";
  };

  roslyn-filewatch-rust = pkgs.rustPlatform.buildRustPackage {
    pname = "roslyn-filewatch-rs";
    version = "0.0.0";
    src = roslyn-filewatch-src;
    sourceRoot = "${roslyn-filewatch-src.name}/rust";
    cargoHash = "sha256-XS3ENNd2ILTVotURgafxa/Ou7JQuUIiAJySYBfAzvyY=";
  };

  roslyn-filewatch = pkgs.vimUtils.buildVimPlugin {
    name = "roslyn-filewatch";
    src = roslyn-filewatch-src;
    doCheck = false;

    postInstall =
      let
        ext = pkgs.stdenv.hostPlatform.extensions.sharedLibrary;
      in
        ''
          mkdir -p $out/lua
          cp ${roslyn-filewatch-rust}/lib/libroslyn_filewatch_rs${ext} $out/lua/roslyn_filewatch_rs${ext}
        '';
  };

  esp32 = pkgs.vimUtils.buildVimPlugin {
    name = "esp32";
    src = pkgs.fetchFromGitHub {
      owner = "Aietes";
      repo = "esp32.nvim";
      rev = "56f4853173b68e358d9a9f4ea7c9fb5502b0f80f";
      hash = "sha256-ovRXebGVOO7Ky2WxfgyrrqxwpmNf4xIQ2QkrYjxcn0s=";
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
      rev = "89504cc58a366c630323a1c737c3c382819edebd";
      hash = "sha256-gqwJlyYI269n5EgmqVvkuNlBdAevEbXIFuXmFBE6d2s=";
    };
  };

  filesystem-mcp = pkgs.rustPlatform.buildRustPackage {
    pname = "rust-mcp-filesystem";
    version = "0.0.0";
    src = pkgs.fetchFromGitHub {
      owner = "rust-mcp-stack";
      repo = "rust-mcp-filesystem";
      rev = "ef4797360ea03eec5375e03a6f10d092dfc6a5e0";
      hash = "sha256-KkqYbbwmj6gd7cV6bNqSLz8en+9e5D4L9VX1sMxl0AU=";
    };
    cargoHash = "sha256-6QKZO0PDZZ99CKxdBXmxSJ7j44Wwx3fdTJihUiSkfw0=";
  };

  # filesystem-mcp = pkgs.buildNpmPackage {
  #   pname = "mcp-server-filesystem";
  #   version = "0.0.0";
  #
  #   src = pkgs.fetchFromGitHub {
  #     owner = "sebastien-rosset";
  #     repo = "modelcontextprotocol-servers";
  #     rev = "2c0012c0ac8da31ab1127cf652ac5dbe9822c389";
  #     hash = "sha256-LT8BGu3Ax6KOzMXj3JjBXxV2F79tu8XX02a6EWduUa8=";
  #   };
  #
  #   nativeBuildInputs = [
  #     pkgs.typescript
  #   ];
  #
  #   dontNpmPrune = true;
  #   npmWorkspace = "src/filesystem";
  #   npmDepsHash = "sha256-oFeczlqBf2jElim1JKdCMUGsV6sH+S6kTi8Rc1m41Rs=";
  #
  #   installPhase = ''
  #     runHook preInstall
  #     mkdir -p $out/lib/node_modules/@modelcontextprotocol/servers
  #     cp -R . $out/lib/node_modules/@modelcontextprotocol/servers
  #     mkdir -p $out/bin
  #     ln -s $out/lib/node_modules/@modelcontextprotocol/servers/src/filesystem/dist/index.js $out/bin/mcp-server-filesystem
  #     runHook postInstall
  #   '';
  #   postInstall = ''
  #     rm -rf $out/lib/node_modules/@modelcontextprotocol/servers/node_modules/@modelcontextprotocol/server-filesystem
  #     rm -rf $out/lib/node_modules/@modelcontextprotocol/servers/node_modules/@modelcontextprotocol/server-memory
  #     rm -rf $out/lib/node_modules/@modelcontextprotocol/servers/node_modules/@modelcontextprotocol/server-everything
  #     rm -rf $out/lib/node_modules/@modelcontextprotocol/servers/node_modules/@modelcontextprotocol/server-sequential-thinking
  #     rm -rf $out/lib/node_modules/@modelcontextprotocol/servers/node_modules/.bin
  #   '';
  # };
in
{
  colorscheme = "sonokai";

  extraPackages = [
    pkgs.fswatch
    pkgs.delve
    pkgs.clang-tools
    pkgs.nodejs
    pkgs.uv
    agent-mcp
    filesystem-mcp
    pkgs.mcp-server-git
  ];

  extraPlugins = [
    pkgs.vimPlugins.sonokai
    (pkgs.vimUtils.buildVimPlugin {
      name = "neotest-vstest";
      src = pkgs.fetchFromGitHub {
        owner = "Nsidorenco";
        repo = "neotest-vstest";
        rev = "8588c3c988c7ed49879dddf937b42681cfa7ce30"; # main
        hash = "sha256-Bqs3yK5OGkOJUv7lJKpUPyIH74x3SudflEIEbWb8i0o=";
      };
      doCheck = false;
    })
    roslyn-filewatch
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
  ];

  plugins = {
    # avante = {
    #   enable = true;
    #   settings = {
    #     provider = "ollama";
    #     providers = {
    #       ollama = {
    #         endpoint = "http://127.0.0.1:11434";
    #         model = "devstral-small-2:24b-instruct-2512-q4_K_M";
    #       };
    #     };
    #   };
    # };

    codecompanion = {
      enable = true;
      settings = {
        interactions = {
          chat = {
            adapter = "ollama";
            opts.system_prompt = builtins.readFile ./codecompanion/system_prompt.txt;
            tools.opts.system_prompt.enabled = false;
          };
        };
        adapters = {
          http = {
            ollama = {
              __raw = ''
                function()
                  return require('codecompanion.adapters').extend('ollama', {
                    env = {
                      url = "http://127.0.0.1:11434",
                    },
                    schema = {
                      model = {
                        default = "qwen3.6:27b",
                      },
                      num_ctx = {
                        default = 32000,
                      },
                    },
                  })
                end
              '';
            };
          };
        };
        mcp = {
          servers = {
            agents = {
              cmd.__raw = ''
                {
                  "${agent-mcp}/bin/AgentMcp",
                  "--config", "${./agent-mcp/master.ini}",
                  "--Mcp:filesystem:Args:1", vim.fn.expand('%:p:h'),
                  "--Mcp:git:Args:1", vim.fn.expand('%:p:h'),
                  "--Mcp:subagents:Args:1", "${./agent-mcp/workers.ini}",
                  "--Mcp:subagents:Args:3", vim.fn.expand('%:p:h'),
                  "--Mcp:subagents:Args:5", vim.fn.expand('%:p:h'),
                }
              '';
              tool_overrides = {
                run_agent = {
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
        filewatching = "off";
      };
    };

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
        rust_analyzer = {
          enable = true;
          installCargo = false;
          installRustc = false;
        };
      };
      keymaps.lspBuf = {
        "gd" = "definition";
        "gD" = "references";
        "K" = "hover";
        "<leader>rn" = "rename";
        # "<leader>ra" = "code_action";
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
          rev = "1c529a1ef9c82e8131e872368415cecc2bb86ea2"; # master
          hash = "sha256-Mw7G/MOtUrWtr7V5srKojVeeGzK/KV57rBUwaOtVAhw=";
        };
      });
      settings = {
        adapters = [
          { __raw = "require('neotest-vstest')"; }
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

    # copilot-lsp = {
    #   enable = true;
    # };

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
        # nes = {
        #   enabled = true;
        #   keymap = {
        #     accept_and_goto = "<leader>l";
        #     dismiss = "<Esc>";
        #   };
        # };
      };
    };
  };

  extraConfigLuaPre = ''
    vim.g.netcoredbg_path = '${pkgs.netcoredbg}/bin/netcoredbg'
    vim.g.gdb_path = '${pkgs.gdb}/bin/gdb'
  '';
  extraConfigLua = builtins.readFile ./config.lua;
}
