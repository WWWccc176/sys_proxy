return {
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
        cuda = { "clang-format" },
      },

      formatters = {
        ["clang-format"] = {
          prepend_args = {
            "--style={BasedOnStyle: InheritParentConfig, IndentWidth: 4, TabWidth: 4, UseTab: Never}",
          },
        },
      },
    },
  },
}
