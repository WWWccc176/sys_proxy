return {
  "hrsh7th/nvim-cmp",
  dependencies = {
    "hrsh7th/cmp-nvim-lsp", -- 核心桥梁：让 cmp 读取 LSP
    "hrsh7th/cmp-buffer",
    "hrsh7th/cmp-path",
    "L3MON4D3/LuaSnip", -- 代码段引擎本身
    "saadparwaiz1/cmp_luasnip", -- 🚨你缺失的这行：让 cmp 能读取 LuaSnip 的内容🚨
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
        ["<C-Space>"] = cmp.mapping.complete(),
        ["<CR>"] = cmp.mapping.confirm({ select = true }), -- 回车确认补全
      }),
      sources = cmp.config.sources({
        { name = "nvim_lsp" }, -- Python 变聪明的关键
        { name = "luasnip" }, -- 现在这行可以正常工作了
      }, {
        { name = "buffer" },
        { name = "path" },
      }),
    })
  end,
}
