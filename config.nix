{ pkgs, ... }:

let
  roslyn-filewatch-src = pkgs.fetchFromGitHub {
    owner = "khoido2003";
    repo = "roslyn-filewatch.nvim";
    rev = "4db2f1202cbf691d3c43797459eccd85cbe16342";
    hash = "sha256-nDe5KwxzTEyZq5yMTER2JXpzZB+1NdbV4smZ6vyo4Ec=";
  };

  roslyn-filewatch-rust = pkgs.rustPlatform.buildRustPackage {
    pname = "roslyn-filewatch-rs";
    version = "unstable";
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
in
{
  colorscheme = "sonokai";

  extraPackages = [
    pkgs.fswatch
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
      key = "<leader>db";
      action = "<cmd>lua require('dap').toggle_breakpoint()<CR>";
      options.desc = "Toggle Breakpoint";
    }
    {
      mode = "n";
      key = "<leader>dc";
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
  ];

  plugins = {
    roslyn = {
      enable = true;
      package = pkgs.vimPlugins.roslyn-nvim.overrideAttrs (old: {
        src = pkgs.fetchFromGitHub {
          owner = "seblyng";
          repo = "roslyn.nvim";
          rev = "b62d1a588765f0aa1b46ed260252c9e456408835"; # main
          hash = "sha256-j5+Kg4B1flk4TwkZKRDW7tHbaoUyE5dKGypXsd9+qSw=";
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
        timeout_ms = 500;
        lsp_fallback = true;
      };
    };

    lsp = {
      enable = true;
      servers = {
        clangd.enable = true;
        nixd.enable = true;
        pyright.enable = true;
        ruff.enable = true;
        asm_lsp.enable = true;
      };
      keymaps.lspBuf = {
        "gd" = "definition";
        "gD" = "references";
        "K" = "hover";
        "<leader>rn" = "rename";
        "<leader>ra" = "code_action";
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

    dap-ui = {
      enable = true;
    };

    neotest = {
      enable = true;
      package = pkgs.vimPlugins.neotest.overrideAttrs (old: {
        src = pkgs.fetchFromGitHub {
          owner = "nvim-neotest";
          repo = "neotest";
          rev = "fd0b7986dd0ae04e38ec7dc0c78a432e3820839c"; # master
          hash = "sha256-tcbO1138SICtWg2ER973KcZvY18QvAW72MW0si6abFI=";
        };
      });
      settings = {
        adapters = [
          { __raw = "require('neotest-vstest')"; }
        ];
      };
      adapters = {
        python.enable = true;
        ctest = {
          enable = true;
          package = pkgs.vimPlugins.neotest-ctest.overrideAttrs (old: {
            src = pkgs.fetchFromGitHub {
              owner = "orjangj";
              repo = "neotest-ctest";
              rev = "1cadcb9ddb88ece4a4c0d0c9d054f80b66e7354c"; # main
              hash = "sha256-LiS/jg/XlMWvpB8CvHNXWiq2rrj2dGj//NsCTGUFjM8=";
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

  extraConfigLua = ''
    require('roslyn_filewatch').setup()

    local dap = require('dap')

    dap.adapters.coreclr = {
      type = 'executable',
      command = '${pkgs.netcoredbg}/bin/netcoredbg',
      args = { '--interpreter=vscode' },
      enrich_config = function(config, on_config)
        local updated_config = vim.deepcopy(config)

        if updated_config.program then
          updated_config.cwd = vim.fn.fnamemodify(updated_config.program, ':h')
        end

        on_config(updated_config)
      end,
    }

    local dbg_cache = {}
    local args_cache = {}

    local get_args = function()
      return coroutine.create(function(co)
        local current_file = vim.fn.expand('%:p')
        local default_args = args_cache[current_file] or ""

        vim.ui.input({ prompt = 'CLI arguments: ', default = default_args }, function(input)
          if input then
            args_cache[current_file] = input
            coroutine.resume(co, vim.split(input, "%s+", { trimempty = true }))
          else
            coroutine.resume(co, dap.ABORT)
          end
        end)
      end)
    end


    local dotnet_configuration = {
      {
        type = 'coreclr',
        name = 'launch - netcoredbg',
        request = 'launch',
        program = function()
          return coroutine.create(function(co)
            local current_file = vim.fn.expand('%:p')
            local current_dir = vim.fn.expand('%:p:h')

            local solution_dir = vim.g.roslyn_nvim_selected_solution;

            local project_match = function(name, path)
              return name:match('%.%w*proj')
            end

            local all_dlls = {}

            local cached_dll = dbg_cache[current_file]

            local cached_dll_found = false

            local projects = vim.fs.find(project_match, { path = current_dir, stop = solution_dir, type = 'file', upward = true, limit = math.huge })

            for _, project in ipairs(projects) do
              local project_name = vim.fn.fnamemodify(project, ':t:r')

              local project_dir = vim.fn.fnamemodify(project, ':h')

              local dlls = vim.fs.find(project_name .. '.dll', { path = project_dir .. '/bin', upward = false, type = 'file', limit = math.huge })

              for _, dll in ipairs(dlls) do
                if cached_dll == dll then
                  cached_dll_found = true
                else
                  table.insert(all_dlls, dll)
                end
              end
            end

            if cached_dll_found then
              table.insert(all_dlls, 1, cached_dll)
            elseif cached_dll then
              table.insert(all_dlls, 1, '[Cached DLL not found]')
            end

            if #all_dlls == 0 then
              local input = vim.fn.input('DLL not found. Provide the path to DLL: ', solution_dir or current_dir)
              coroutine.resume(co, input)
            else
              local format_item = function(item)
                if item == cached_dll then
                  return ' ' .. item
                else
                  return '  ' .. item
                end
              end
              vim.ui.select(all_dlls, { prompt = 'Select DLL:', format_item = format_item }, function(choice, idx)
                if choice and (not cached_dll or cached_dll_found or idx ~= 1) then
                  dbg_cache[current_file] = choice
                  coroutine.resume(co, choice)
                else
                  coroutine.resume(co, dap.ABORT)
                end
              end)
            end
          end)
        end,
        args = get_args,
      }
    }

    dap.configurations.cs = dotnet_configuration
    dap.configurations.vb = dotnet_configuration
    dap.configurations.fsharp = dotnet_configuration

    dap.adapters.gdb = {
      type = 'executable',
      command = '${pkgs.gdb}/bin/gdb',
      args = { '--interpreter=dap', '--eval-command', 'set print pretty on' },
    }

    local gdb_configuration = {
      {
        type = 'gdb',
        name = 'launch - gdb',
        request = 'launch',
        program = function()
          return coroutine.create(function(co)
            local current_file = vim.fn.expand('%:p')
            local default_executable = dbg_cache[current_file] or vim.fn.getcwd() .. '/'

            vim.ui.input({ prompt = 'Path to executable: ', default = default_executable, completion = 'file' }, function(input)
              if input then
                dbg_cache[current_file] = input
                coroutine.resume(co, input)
              else
                coroutine.resume(co, dap.ABORT)
              end
            end)
          end)
        end,
        args = get_args,
      }
    }

    dap.configurations.cpp = gdb_configuration
    dap.configurations.c = gdb_configuration
    dap.configurations.asm = gdb_configuration
  '';
}
