return {
  {
    "lervag/vimtex",
    lazy = false, -- 建议对 VimTeX 禁用懒加载，避免一些怪问题
    init = function()
      -- 1. 设定 PDF 阅读器为 Zathura
      vim.g.vimtex_view_method = "zathura"

      -- 2. 禁止 Quickfix 窗口自动弹出
      -- 0: 从不自动弹出 (推荐，想看错误时手动按 \le)
      -- 1: 有错误或警告时弹出
      -- 2: 只有报错时弹出 (不包含警告)
      vim.g.vimtex_quickfix_mode = 0

      -- 即使你设为 2，也可以进一步忽略特定的警告（比如 Underfull \hbox）
      vim.g.vimtex_quickfix_ignore_filters = {
        "Underfull",
        "Overfull",
      }
    end,
    config = function()
      -- 3. 实现“自动保存”从而触发“自动编译”
      -- 当你离开插入模式(InsertLeave) 或 文本发生变化(TextChanged) 时，自动保存
      vim.api.nvim_create_autocmd({ "InsertLeave", "TextChanged" }, {
        pattern = "*.tex",
        callback = function()
          -- 只有当文件有修改时才保存，避免不必要的写入
          if vim.fn.getbufinfo("%")[1].changed == 1 then
            vim.cmd("silent! write")
          end
        end,
      })
    end,
  },
}
