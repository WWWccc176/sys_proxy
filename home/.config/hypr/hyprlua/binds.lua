-- 快捷键

local mainMod = "SUPER"
local terminal = "kitty"
local fileManager = "thunar"
local menu = "wofi --show drun"

-- 核心快捷键
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))

-- 焦点切换
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- 工作区切换，以及把当前窗口移动到对应工作区
for workspace = 1, 9 do
    local key = tostring(workspace)
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
end

-- 鼠标移动与调整窗口大小
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- 框选截图到临时文件，并将 file:// URI 写入剪贴板
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd([[
sh -c 'f="/tmp/ai_shot_$(date +%s).png"; grim -g "$(slurp)" "$f" && echo -n "file://$f" | wl-copy -t text/uri-list'
]]))

-- 选区截图到剪贴板，再交给 swappy 编辑
hl.bind("ALT + A", hl.dsp.exec_cmd([[
grim -g "$(slurp)" - | wl-copy && wl-paste | swappy -f -
]]))

-- 通知中心、剪贴板历史、切换壁纸
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("swaync-client -t -sw"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd([[
cliphist list | wofi --dmenu --prompt "剪贴板记忆" | cliphist decode | wl-copy
]]))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/change_wallpaper.sh"))

-- 多媒体按键：锁屏时可用；音量和亮度按键支持长按连发
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 3%+"),
    { locked = true, repeating = true }
)

hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 3%-"),
    { locked = true, repeating = true }
)

hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true }
)

hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true }
)

hl.bind(
    "XF86MonBrightnessUp",
    hl.dsp.exec_cmd("brightnessctl s 3%+"),
    { locked = true, repeating = true }
)

hl.bind(
    "XF86MonBrightnessDown",
    hl.dsp.exec_cmd("brightnessctl s 3%-"),
    { locked = true, repeating = true }
)
