-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")
-- ~/.config/nvim/init.lua 或插件配置区块
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  -- LSP 配置
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp", -- 为 LSP 补全提供能力
    },
    config = function()
      local lspconfig = require("lspconfig")
      local capabilities = require("cmp_nvim_lsp").default_capabilities()

      -- Python 语言服务器：pyright（最易用，功能全）
      lspconfig.pyright.setup({
        capabilities = capabilities,
        -- 可选：自定义设置
        settings = {
          python = {
            analysis = {
              typeCheckingMode = "basic",
              autoImportCompletions = true,
            },
          },
        },
      })

      -- 若偏好 pylsp（python-lsp-server），则替换为：
      -- lspconfig.pylsp.setup({ capabilities = capabilities })
    end,
  },

  -- 自动补全 nvim-cmp
  {
    "hrsh7th/nvim-cmp",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp", -- LSP 补全源
      "hrsh7th/cmp-buffer", -- 缓冲区词补全（可选）
      "hrsh7th/cmp-path", -- 路径补全（可选）
      "L3MON4D3/LuaSnip", -- 代码片段引擎
      "saadparwaiz1/cmp_luasnip", -- LuaSnip 补全源
    },
    config = function()
      local cmp = require("cmp")
      cmp.setup({
        snippet = {
          expand = function(args)
            require("luasnip").lsp_expand(args.body)
          end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-b>"] = cmp.mapping.scroll_docs(-4),
          ["<C-f>"] = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<CR>"] = cmp.mapping.confirm({ select = true }),
        }),
        sources = cmp.config.sources({
          { name = "nvim_lsp" }, -- LSP 补全（Python 专用）
          { name = "luasnip" }, -- 代码片段
        }, {
          { name = "buffer" }, -- 当前缓冲区词
          { name = "path" }, -- 文件路径
        }),
      })
    end,
  },

  -- 可选：代码片段库（提供 Python 常用片段）
  {
    "rafamadriz/friendly-snippets",
    dependencies = { "L3MON4D3/LuaSnip" },
    config = function()
      require("luasnip.loaders.from_vscode").lazy_load()
    end,
  },

  -- 可选：Python 调试（nvim-dap）
  {
    "mfussenegger/nvim-dap",
    config = function()
      -- 需额外安装 debugpy，详见 nvim-dap 文档
    end,
  },
})
