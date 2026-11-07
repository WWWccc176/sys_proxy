return {
  {
    "saghen/blink.cmp",
    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      keymap = {
        -- 'default' preset 包含了基础的按键配置 (如 C-space 触发等)
        -- 我们在这里手动覆盖 Tab, Shift-Tab 和 Enter 的行为
        preset = "default",

        -- Tab: 如果菜单可见，选择下一个；如果是代码片段跳转点，跳转；否则执行默认 Tab
        ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },

        -- Shift-Tab: 如果菜单可见，选择上一个；如果是代码片段跳转点，回退；否则执行默认 Shift-Tab
        ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },

        -- Enter: 如果菜单可见，确认选择；否则换行
        ["<CR>"] = { "accept", "fallback" },
      },
    },
  },
}
