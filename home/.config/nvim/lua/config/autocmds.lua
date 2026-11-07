-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")
-- 在文本区模拟 Vim 的 EndOfBuffer ~
local eob_ns = vim.api.nvim_create_namespace("text_area_eob_tilde")

local function apply_eob_highlight()
  vim.api.nvim_set_hl(0, "EndOfBuffer", {
    fg = "#A3E635", -- TokyoNight 风格的柔和苹果绿
    bg = "NONE",
  })
end

local function should_draw(buf)
  local bt = vim.bo[buf].buftype
  return bt == "" or bt == "acwrite"
end

local function draw_text_area_eob()
  local buf = vim.api.nvim_get_current_buf()

  if not should_draw(buf) then
    return
  end

  vim.api.nvim_buf_clear_namespace(buf, eob_ns, 0, -1)

  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count <= 0 then
    return
  end

  local height = vim.api.nvim_win_get_height(0)

  local virt_lines = {}
  for _ = 1, height do
    table.insert(virt_lines, {
      { "~", "EndOfBuffer" },
    })
  end

  vim.api.nvim_buf_set_extmark(buf, eob_ns, line_count - 1, 0, {
    virt_lines = virt_lines,
    virt_lines_above = false,

    -- 关键：false 表示不要画到最左边，而是跟随文本区；
    -- true 才是绕过 sign/number/fold column 直接画到窗口最左侧。
    virt_lines_leftcol = false,

    hl_mode = "combine",
  })
end

apply_eob_highlight()

vim.api.nvim_create_autocmd("ColorScheme", {
  callback = apply_eob_highlight,
})

vim.api.nvim_create_autocmd({
  "BufEnter",
  "BufWinEnter",
  "WinEnter",
  "VimResized",
  "TextChanged",
  "TextChangedI",
}, {
  callback = vim.schedule_wrap(function()
    apply_eob_highlight()
    draw_text_area_eob()
  end),
})

local function set_line_number_colors()
  -- 当前行上方的相对行号
  vim.api.nvim_set_hl(0, "LineNrAbove", {
    fg = "#7ff5a8",
    bg = "NONE",
  })

  -- 当前行下方的相对行号
  vim.api.nvim_set_hl(0, "LineNrBelow", {
    fg = "#4cf5f2",
    bg = "NONE",
  })

  -- 当前行行号保持你原来的橙色
  vim.api.nvim_set_hl(0, "CursorLineNr", {
    fg = "#ff6666",
    bg = "NONE",
    bold = true,
  })
end

set_line_number_colors()

vim.api.nvim_create_autocmd({
  "ColorScheme",
  "VimEnter",
  "UIEnter",
  "BufEnter",
  "WinEnter",
}, {
  callback = set_line_number_colors,
})

local c_indent_group = vim.api.nvim_create_augroup("c_family_indent", {
  clear = true,
})

vim.api.nvim_create_autocmd("FileType", {
  group = c_indent_group,
  pattern = { "c", "cpp", "cuda" },
  callback = function()
    vim.opt_local.expandtab = true
    vim.opt_local.tabstop = 4
    vim.opt_local.shiftwidth = 4
    vim.opt_local.softtabstop = 4
  end,
})

-- 禁用 LaTeX 和 Typst 文件中的拼写检查。
-- 不影响 LSP 诊断、语法错误、编译错误和其他文件类型。
local no_spell_tex_typst_group = vim.api.nvim_create_augroup("no_spell_tex_typst", { clear = true })

local function disable_spell_for_tex_typst()
  vim.opt_local.spell = false
end

-- 新打开对应文件类型时关闭拼写检查。
vim.api.nvim_create_autocmd("FileType", {
  group = no_spell_tex_typst_group,
  pattern = {
    "tex",
    "plaintex",
    "latex",
    "typst",
  },
  callback = disable_spell_for_tex_typst,
})

-- 防止 LazyVim 或其他文件类型配置稍后重新开启 spell。
vim.api.nvim_create_autocmd({
  "BufEnter",
  "BufWinEnter",
}, {
  group = no_spell_tex_typst_group,
  pattern = {
    "*.tex",
    "*.typ",
  },
  callback = disable_spell_for_tex_typst,
})
