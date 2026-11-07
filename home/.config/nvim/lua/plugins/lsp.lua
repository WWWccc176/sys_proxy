return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        pyright = {
          settings = {
            python = {
              analysis = {
                -- 关闭类型检查，只保留基础的语法解析用于补全
                typeCheckingMode = "off",
                -- 忽略缺失的导入警告
                reportMissingImports = false,
                -- 仅对打开的文件进行诊断，减轻性能压力
                diagnosticMode = "openFilesOnly",
              },
            },
          },
        },
      },
    },
  },
}
