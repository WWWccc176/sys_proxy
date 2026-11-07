vim.opt.clipboard = "unnamedplus"
-- 开启自动换行
vim.opt.wrap = true
-- 确保换行是在单词边界处进行，而不是生硬地把一个单词从中间切断（这更像 VSCode 的行为）
vim.opt.linebreak = true
--自动格式化
vim.g.autoformat = true
--vim.opt.fillchars:append({
--  eob = "~",
--})
---- 隐藏 Neovim 原生 EndOfBuffer 的左侧 ~
--vim.opt.fillchars:append({
--  eob = " ",
--})
--
---- 颜色支持
--vim.opt.termguicolors = true
