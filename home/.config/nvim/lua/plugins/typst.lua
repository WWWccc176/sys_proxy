local uv = vim.uv or vim.loop

-- 正在等待首次成功编译的计时器。
local waiters = {}

-- 当前 Nvim 会话中已经初始化过的临时 PDF。
local initialized = {}

local function stop_waiter(pdf)
  local timer = waiters[pdf]

  if not timer then
    return
  end

  waiters[pdf] = nil

  pcall(function()
    timer:stop()
    timer:close()
  end)
end

-- 计算源码、项目根目录和临时 PDF 路径。
--
-- test.typ
--   -> .typst-preview/test.pdf
--
-- chapters/intro.typ
--   -> .typst-preview/chapters/intro.pdf
local function get_paths(bufnr)
  local source = vim.api.nvim_buf_get_name(bufnr)

  if source == "" or not source:match("%.typ$") then
    return nil
  end

  source = vim.fs.normalize(source)

  local root = vim.fs.root(source, { ".git" })
    or vim.fs.dirname(source)

  root = vim.fs.normalize(root)

  local relative

  if source:sub(1, #root + 1) == root .. "/" then
    relative = source:sub(#root + 2)
  else
    relative = vim.fs.basename(source)
  end

  local relative_dir = vim.fs.dirname(relative)

  if relative_dir == "." then
    relative_dir = ""
  end

  local name = vim.fn.fnamemodify(relative, ":t:r")

  local pdf = vim.fs.joinpath(
    root,
    ".typst-preview",
    relative_dir,
    name .. ".pdf"
  )

  return {
    source = source,
    root = root,
    pdf = pdf,
  }
end

local function get_tinymist(bufnr)
  return vim.lsp.get_clients({
    name = "tinymist",
    buffer = bufnr,
  })[1]
end

local function open_zathura(pdf)
  if vim.fn.executable("/usr/bin/zathura") ~= 1 then
    vim.notify(
      "找不到 /usr/bin/zathura",
      vim.log.levels.ERROR
    )
    return false
  end

  local job = vim.fn.jobstart(
    {
      "/usr/bin/zathura",
      pdf,
    },
    {
      detach = true,
      stdin = "null",
      cwd = vim.fs.dirname(pdf),
    }
  )

  if job <= 0 then
    vim.notify(
      "无法启动 Zathura：" .. pdf,
      vim.log.levels.ERROR
    )
    return false
  end

  return true
end

-- 等待首次成功编译。
--
-- 当前源码有错误时，PDF 不存在，计时器会继续等待。
-- 错误修复后，Tinymist 自动生成 PDF，然后打开 Zathura。
local function wait_and_auto_open(bufnr, pdf)
  if waiters[pdf] then
    return
  end

  local timer = uv.new_timer()

  if not timer then
    vim.notify(
      "无法创建 Typst 预览计时器",
      vim.log.levels.ERROR
    )
    return
  end

  waiters[pdf] = timer

  timer:start(
    100,
    250,
    vim.schedule_wrap(function()
      if not vim.api.nvim_buf_is_valid(bufnr) then
        stop_waiter(pdf)
        return
      end

      local stat = uv.fs_stat(pdf)

      if not stat or stat.type ~= "file" or stat.size == 0 then
        return
      end

      stop_waiter(pdf)
      open_zathura(pdf)
    end)
  )
end

-- 等待手动导出的文件真正写入磁盘，然后打开。
local function reopen_when_ready(pdf, attempt)
  attempt = attempt or 1

  local stat = uv.fs_stat(pdf)

  if stat and stat.type == "file" and stat.size > 0 then
    stop_waiter(pdf)

    if open_zathura(pdf) then
      vim.notify(
        "Typst 编译完成，已打开 PDF 预览",
        vim.log.levels.INFO
      )
    end

    return
  end

  if attempt >= 20 then
    vim.notify(
      "Typst 返回成功，但没有找到 PDF：\n" .. pdf,
      vim.log.levels.ERROR
    )
    return
  end

  vim.defer_fn(function()
    reopen_when_ready(pdf, attempt + 1)
  end, 100)
end

-- 调用 Tinymist 手动导出 PDF。
local function export_pdf(bufnr, reopen)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end

  local paths = get_paths(bufnr)

  if not paths then
    vim.notify(
      "当前缓冲区不是 Typst 文件",
      vim.log.levels.WARN
    )
    return
  end

  local client = get_tinymist(bufnr)

  if not client then
    vim.notify(
      "当前文件没有连接 Tinymist，请检查 :LspInfo",
      vim.log.levels.ERROR
    )
    return
  end

  vim.fn.mkdir(vim.fs.dirname(paths.pdf), "p")

  client:exec_cmd(
    {
      title = "Export Typst PDF",
      command = "tinymist.exportPdf",
      arguments = {
        paths.source,
      },
    },
    {
      bufnr = bufnr,
    },
    function(err)
      vim.schedule(function()
        if err then
          local message = err.message
            or vim.inspect(err)

          vim.notify(
            "Typst 编译失败：\n" .. message,
            vim.log.levels.ERROR
          )

          return
        end

        if reopen then
          reopen_when_ready(paths.pdf)
        end
      end)
    end
  )
end

return {
  {
    "neovim/nvim-lspconfig",

    opts = {
      servers = {
        tinymist = {
          mason = false,
          cmd = {
            "/usr/bin/tinymist",
          },

          single_file_support = true,

          settings = {
            formatterMode = "typstyle",

            -- 输入代码时自动增量导出。
            exportPdf = "onType",

            -- 临时 PDF 不放在项目根目录。
            outputPath = "$root/.typst-preview/$dir/$name",

            -- 使用系统字体，包括系统中文字体。
            systemFonts = true,

            -- 保证启用完整编译和诊断。
            syntaxOnly = "disable",
          },

          on_attach = function(client, bufnr)
            if client.name ~= "tinymist" then
              return
            end

            if vim.bo[bufnr].filetype ~= "typst" then
              return
            end

            local paths = get_paths(bufnr)

            if not paths then
              return
            end

            vim.fn.mkdir(
              vim.fs.dirname(paths.pdf),
              "p"
            )

            -- 每次首次打开该文件时删除旧临时 PDF。
            --
            -- 这样当前源码存在错误时，不会把上一次会话的
            -- 旧 PDF 误认为当前编译成功。
            if not initialized[paths.pdf] then
              initialized[paths.pdf] = true
              pcall(uv.fs_unlink, paths.pdf)
            end

            -- 等待首次成功编译并自动打开 Zathura。
            wait_and_auto_open(bufnr, paths.pdf)

            -- 文件刚打开时立即请求一次编译。
            vim.defer_fn(function()
              if vim.api.nvim_buf_is_valid(bufnr) then
                export_pdf(bufnr, false)
              end
            end, 300)

            -- \ll：手动编译并重新打开一个 Zathura 窗口。
            vim.keymap.set(
              "n",
              "<localleader>ll",
              function()
                export_pdf(bufnr, true)
              end,
              {
                buffer = bufnr,
                silent = true,
                desc = "Compile Typst and reopen PDF",
              }
            )

            -- 缓冲区被彻底关闭时清理状态。
            vim.api.nvim_create_autocmd(
              "BufWipeout",
              {
                buffer = bufnr,
                once = true,

                callback = function()
                  stop_waiter(paths.pdf)
                  initialized[paths.pdf] = nil
                end,
              }
            )
          end,
        },
      },
    },
  },

  -- 不使用浏览器预览，只使用 Zathura。
  {
    "chomosuke/typst-preview.nvim",
    enabled = false,
  },
}
