return {
  --渐变高亮缩进线 (保持之前的优化版本：全亮、由深到浅蓝)
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    opts = function(_, opts)
      local highlight = {
        "IndentLevel1",
        "IndentLevel2",
        "IndentLevel3",
        "IndentLevel4",
        "IndentLevel5",
        "IndentLevel6",
      }

      local hooks = require("ibl.hooks")
      hooks.register(hooks.type.HIGHLIGHT_SETUP, function()
        vim.api.nvim_set_hl(0, "IndentLevel1", { fg = "#2f3b54" }) -- 极深蓝 (背景融合)
        vim.api.nvim_set_hl(0, "IndentLevel2", { fg = "#3d59a1" }) -- 深蓝
        vim.api.nvim_set_hl(0, "IndentLevel3", { fg = "#5d80b6" }) -- 灰蓝
        vim.api.nvim_set_hl(0, "IndentLevel4", { fg = "#7aa2f7" }) -- TokyoNight青
        vim.api.nvim_set_hl(0, "IndentLevel5", { fg = "#a6c8ff" }) -- 浅蓝
        vim.api.nvim_set_hl(0, "IndentLevel6", { fg = "#c0caf5" }) -- 极浅白蓝
      end)

      opts.indent = opts.indent or {}
      opts.indent.highlight = highlight
      opts.indent.char = "│" -- 实心明亮线
      opts.scope = opts.scope or {}
      opts.scope.enabled = false -- 禁用 IBL 自己的 scope
    end,
  },
}
