--return {
--  {
--    "folke/tokyonight.nvim",
--    opts = {
--      style = "moon",
--      transparent = true,
--      styles = {
--        sidebars = "transparent",
--        floats = "transparent",
--      },
--    },
--  },
--
--  {
--    "LazyVim/LazyVim",
--    opts = {
--      colorscheme = "tokyonight",
--    },
--  },
--}
--return {
--  {
--    "folke/tokyonight.nvim",
--    opts = {
--      style = "moon",
--      transparent = true,
--      styles = {
--        sidebars = "transparent",
--        floats = "transparent",
--      },
--
--      on_highlights = function(hl, colors)
--        hl.LineNrAbove = {
--          fg = "#6eebba",
--          bg = "NONE",
--        }
--      end,
--    },
--  },
--
--  {
--    "LazyVim/LazyVim",
--    opts = {
--      colorscheme = "tokyonight",
--    },
--  },
--}
return {
  {
    "folke/tokyonight.nvim",
    opts = {
      style = "moon",
      transparent = true,
      styles = {
        sidebars = "transparent",
        floats = "transparent",
      },
    },
  },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight",
    },
  },
}
