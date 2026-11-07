# Waybar 工作区点击修复

2026-09-28：Waybar 0.15.0 的数字工作区按钮使用旧的 `dispatch workspace N`，
在当前 Hyprland Lua 配置下报语法错误。此目录中的 Waybar 基于官方 0.15.0，
只将当前配置使用的数字工作区点击命令改为
`dispatch hl.dsp.focus({ workspace = N })`。完整源码差异见 `workspace-lua-click.patch`。

源码：https://codeload.github.com/Alexays/Waybar/tar.gz/refs/tags/0.15.0

源码压缩包 SHA-256：
`21c2bbef88c40473c355003582f9331d2f9b8a01efdcce0935edfc5f6b023a3e`

上游同类问题：https://github.com/Alexays/Waybar/issues/5008

编译使用系统现有库，Meson 参数：
`--prefix=/usr --sysconfdir=/etc --buildtype=release --wrap-mode=nofallback --auto-features=enabled -Dexperimental=true -Dcava=disabled -Dman-pages=disabled -Dtests=disabled -Drfkill=enabled`。
发行版 `0.15.0-3` 构建配方的 SHA-256 与已安装包的 `.BUILDINFO` 相符；
源码的 BLAKE2 校验也与配方一致。运行所需动态库与系统版相同，并启用系统版的 RFKill 支持。
编译工具临时放在 `/tmp`；运行本程序不依赖这些临时文件。

`hypr/hyprlua/autostart.lua` 中原来的 `hl.exec_cmd("waybar")` 改为
`hl.exec_cmd("$HOME/.config/waybar/local-fix/waybar")`。
现有 `waybar/config`、`waybar/style.css` 继续原样使用。系统 `/usr/bin/waybar` 未覆盖。

这是本地修复版，系统包升级不会自动更新本文件。系统 Waybar 正式兼容 Lua 后，
可把上述自启动行改回 `hl.exec_cmd("waybar")`，并重启 Waybar。
回退时只修改上述自启动行。
