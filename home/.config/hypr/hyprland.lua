-- Hyprland 主配置（Lua）
-- 由旧的 hyprland.conf 迁移而来。
-- 旧 hyprland.conf 可保留用于回退；Hyprland 启动时若发现本文件，会优先加载本文件。

require("hyprlua.monitors")
require("hyprlua.environment")
require("hyprlua.autostart")
require("hyprlua.appearance")
require("hyprlua.workspaces")
require("hyprlua.binds")

hl.window_rule({ match = { class = "^kitty$" }, fullscreen_state = "0 0" })
