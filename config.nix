{ pkgs, lib, config, ... }:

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
in
{
  options = {
    image-backend = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [
        "kitty"
        "ueberzug"
        "sixel"
      ]);
      default = null;
      description = "The backend to use for displaying images";
    };
  };

  imports = [
    ./codecompanion.nix
  ];

  config = {
    withPython3 = false;
    withRuby = false;

    colorscheme = "sonokai";

    extraPackages = [
      pkgs.fswatch
      pkgs.delve
      pkgs.clang-tools
      pkgs.vscode-extensions.vadimcn.vscode-lldb.adapter
    ] ++ lib.optional (config.image-backend != null) pkgs.imagemagick
      ++ lib.optional (config.image-backend == "ueberzug") pkgs.ueberzugpp;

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
      python3Dependencies = [];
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
      {
        mode = "n";
        key = "<leader>nr";
        action.__raw = "require('quarto.runner').run_cell";
        options.desc = "Run Current Cell";
      }
      {
        mode = "n";
        key = "<leader>nA";
        action.__raw = "require('quarto.runner').run_all";
        options.desc = "Run All Cells";
      }
      {
        mode = "n";
        key = "<leader>na";
        action.__raw = "require('quarto.runner').run_above";
        options.desc = "Run All Cells Above";
      }
      {
        mode = "n";
        key = "<leader>ni";
        action = "<cmd>MoltenInterrupt<CR>";
        options.desc = "Interrupt Cell";
      }
      {
        mode = "n";
        key = "<leader>nn";
        action = "<cmd>MoltenInit<CR>";
        options.desc = "Initialize Notebook";
      }
      {
        mode = "n";
        key = "<leader>noe";
        action = "<cmd>MoltenExportOutput!<CR>";
        options.desc = "Export Output";
      }
      {
        mode = "n";
        key = "<leader>noi";
        action = "<cmd>MoltenImportOutput<CR>";
        options.desc = "Import Output";
      }
      {
        mode = "n";
        key = "<leader>noo";
        action = "<cmd>noautocmd MoltenEnterOutput<CR>";
        options.desc = "Enter Output";
      }
      {
        mode = "n";
        key = "<leader>nop";
        action = "<cmd>MoltenImagePopup<CR>";
        options.desc = "Open Image Popup";
      }
    ];

    plugins = {
      image = lib.mkIf (config.image-backend != null) {
        enable = true;
        settings = {
          backend = config.image-backend;
          processor = "magick_rock";
        };
      };

      molten = {
        enable = true;
        settings = {
          auto_open_output = false;
          image_provider = if config.image-backend == null then null else "image.nvim";
          wrap_output = true;
          virt_text_output = true;
          virt_lines_off_by_1 = true;
        };
      };

      quarto = {
        enable = true;
        settings = {
          lspFeatures = {
            languages = ["python"];
            chunks = "all";
            diagnostics = {
              enabled = true;
              triggers = ["BufWritePost"];
            };
            completion.enabled = true;
          };
          codeRunner = {
            enabled = true;
            default_method = "molten";
          };
        };
      };

      jupytext = {
        enable = true;
        settings = {
          style = "markdown";
          output_extension = "md";
          force_ft = "quarto";
        };
      };

      neo-tree = {
        enable = true;
        settings = {
          close_if_last_window = true;
          enable_git_status = true;
          enable_diagnostics = true;
          log_to_file = false;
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
          ruff = {
            enable = true;
            onAttach.function = ''
              client.server_capabilities.hoverProvider = false
            '';
          };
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
        highlight.enable = true;
        indent.enable = true;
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
      vim.g.python3_host_prog = vim.fn.exepath('python3')
      vim.g.loaded_python3_provider = nil
    '';
    extraConfigLua = builtins.readFile ./config.lua;
  };
}
