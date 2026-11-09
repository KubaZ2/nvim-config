vim.g.python3_host_prog = vim.fn.exepath('python3')
vim.g.loaded_python3_provider = nil

function create_notebook()
  function log(msg, level)
    vim.schedule(function()
      vim.notify(msg, level)
    end)
  end

  local co
  co = coroutine.create(function()
    vim.ui.input({ prompt = "Enter notebook format: " }, function(input)
      if input then
        coroutine.resume(co, input)
      else
        coroutine.resume(co, nil)
      end
    end)

    local format = coroutine.yield()

    if not format then
      log("Notebook creation cancelled", vim.log.levels.INFO)
      return
    end

    vim.ui.input({ prompt = "Enter notebook name: " }, function(name)
      if name then
        coroutine.resume(co, name)
      else
        coroutine.resume(co, nil)
      end
    end)

    local name = coroutine.yield()

    if not name then
      log("Notebook creation cancelled", vim.log.levels.INFO)
      return
    end

    vim.ui.input({ prompt = "Enter notebook kernel: " }, function(kernel)
      if kernel then
        coroutine.resume(co, kernel)
      else
        coroutine.resume(co, nil)
      end
    end)

    local kernel = coroutine.yield()

    if not kernel then
      log("Notebook creation cancelled", vim.log.levels.INFO)
      return
    end

    vim.system({ "jupytext", "--set-kernel", kernel, "--to", format, "-o", name .. "." .. format, "-q" }, nil, function(result)
      if result.code == 0 then
        log("Notebook created successfully: " .. name, vim.log.levels.INFO)
      else
        log("Failed to create notebook: " .. result.stderr, vim.log.levels.ERROR)
      end
    end)
  end)

  coroutine.resume(co)
end
