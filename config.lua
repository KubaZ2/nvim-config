local esp32_indicators = vim.fs.find({ 'sdkconfig', 'sdkconfig.defaults' }, {
  path = vim.fn.getcwd(),
  upward = true,
  type = 'file',
  limit = 1,
})

local is_esp32 = #esp32_indicators > 0

if is_esp32 then
  function esp32()
    return require('esp32')
  end

  esp32().find_esp_clangd = function()
    for dir in string.gmatch(vim.env.PATH, "([^:]+)") do
      local candidate = dir .. "/clangd"

      if vim.fn.executable(candidate) == 1 then
        local version = vim.fn.system({candidate, "--version"})
        if version and version:match("espressif") then
          return candidate
        end
      end
    end
    return nil
  end

  esp32().setup()

  local config = esp32().lsp_config()

  config.capabilities = require("blink-cmp").get_lsp_capabilities(config.capabilities)

  vim.lsp.config('clangd', config)

  function command(cmd)
    esp32().command(cmd)
  end

  local esp32_keymap = {
    {
      key = '<leader>ep',
      action = function()
        local ports = esp32().list_ports()
        vim.ui.select(
          ports,
          {
            prompt = 'Select port:',
            format_item = function(item)
              return item.port
            end,
          },
          function(choice)
            if choice then
              esp32().state.last_port = choice.port
            end
          end
        )
      end,
      mode = 'n',
      options = { desc = 'Select port' },
    },
    {
      key = '<leader>et',
      action = function()
        local list_cmd = esp32().make_idf_command('--list-targets')

        local obj = vim.system(vim.split(list_cmd, ' '), { text = true }, function(obj)
          if obj.code ~= 0 then
            vim.notify('Failed to list targets: ' .. obj.stderr, vim.log.levels.ERROR)
            return
          end

          local targets = vim.split(obj.stdout, '\n', { trimempty = true })

          vim.ui.select(
            targets,
            {
              prompt = 'Select target:',
            },
            function(choice)
              if choice then
                command('set-target ' .. choice)
              end
            end
          )
        end)
      end,
      mode = 'n',
      options = { desc = 'Select target' },
    },
    {
      key = '<leader>eb',
      action = function()
        esp32().build()
      end,
      mode = 'n',
      options = { desc = 'Build' },
    },
    {
      key = '<leader>ef',
      action = function()
        command('flash')
      end,
      mode = 'n',
      options = { desc = 'Flash' },
    },
    {
      key = '<leader>er',
      action = function()
        command('monitor')
      end,
      mode = 'n',
      options = { desc = 'Monitor' },
    },
    {
      key = '<leader>em',
      action = function()
        command('menuconfig')
      end,
      mode = 'n',
      options = { desc = 'Menuconfig' },
    },
    {
      key = '<leader>ec',
      action = function()
        command('clean')
      end,
      mode = 'n',
      options = { desc = 'Clean' },
    },
    {
      key = '<leader>eg',
      action = function()
        esp32().reconfigure()
      end,
      mode = 'n',
      options = { desc = 'Reconfigure' },
    },
    {
      key = '<leader>ei',
      action = function()
        esp32().info()
      end,
      mode = 'n',
      options = { desc = 'Info' },
    },
  }

  for _, mapping in ipairs(esp32_keymap) do
    vim.keymap.set(mapping.mode, mapping.key, mapping.action, mapping.options)
  end
else
  vim.lsp.config('clangd', {
    capabilities = require("blink-cmp").get_lsp_capabilities(vim.lsp.protocol.make_client_capabilities()),
  })
end

vim.lsp.enable('clangd')

local dap = require('dap')

dap.adapters.coreclr = {
  type = 'executable',
  command = vim.g.netcoredbg_path,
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

local function split_args(input)
  local args = {}

  local current_arg = nil

  local in_quote = false
  local escaped = false

  for i = 1, #input do
    local c = input:sub(i, i)

    if c == '"' then
      if escaped then
        current_arg = (current_arg or '') .. '"'
        escaped = false
      else
        current_arg = current_arg or ''
        in_quote = not in_quote
      end
    elseif c == '\\' then
      if escaped then
        current_arg = (current_arg or '') .. '\\'
      end

      escaped = not escaped
    else
      if escaped then
        return nil, "Cannot escape a '" .. c .. "'"
      end

      if c == ' ' and not in_quote then
        if current_arg then
          table.insert(args, current_arg)
          current_arg = nil
        end
      else
        current_arg = (current_arg or '') .. c
      end
    end
  end

  if in_quote then
    return nil, 'Quote not closed'
  end

  if escaped then
    return nil, 'Trailing escape character'
  end

  if current_arg then
    table.insert(args, current_arg)
  end

  return args
end

local function get_args()
  return coroutine.create(function(dap_co)
    local current_file = vim.fn.expand('%:p')
    local current_input = args_cache[current_file] or ''

    local prompt_text = 'CLI arguments: '

    local input_loop_co = coroutine.create(function()
      while true do
        local current_thread = coroutine.running()

        vim.ui.input({ prompt = prompt_text, default = current_input }, function(input)
          coroutine.resume(current_thread, input)
        end)

        local input = coroutine.yield()

        if not input then
          coroutine.resume(dap_co, dap.ABORT)
          break
        end

        args_cache[current_file] = input

        local args, err = split_args(input)

        if args then
          coroutine.resume(dap_co, args)
          break
        end

        prompt_text = string.format('[Error: %s] CLI arguments: ', err)
        current_input = input
      end
    end)

    coroutine.resume(input_loop_co)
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
        elseif cached_dll and vim.fn.filereadable(cached_dll) == 1 then
          table.insert(all_dlls, 1, cached_dll)
          cached_dll_found = true
        end

        if #all_dlls == 0 then
          vim.ui.input({ prompt = 'DLL not found. Provide the path to DLL: ', default = current_dir, completion = 'file' }, function(input)
            if input then
              dbg_cache[current_file] = input
              coroutine.resume(co, input)
            else
              coroutine.resume(co, dap.ABORT)
            end
          end)
        else
          if cached_dll and not cached_dll_found then
            table.insert(all_dlls, 1, '[Cached DLL not found: ' .. cached_dll .. ']')
          end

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
  command = vim.g.gdb_path,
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

if vim.env.SSH_TTY then
  local osc52 = require('vim.ui.clipboard.osc52')

  vim.g.clipboard = {
    name = 'OSC 52',
    copy = {
      ['+'] = osc52.copy('+'),
      ['*'] = osc52.copy('*'),
    },
    paste = {
      ['+'] = osc52.paste('+'),
      ['*'] = osc52.paste('*'),
    },
  }
end
