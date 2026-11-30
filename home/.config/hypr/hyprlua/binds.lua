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

-- 切换键长按：立即执行，800ms 后开始每 250ms 执行；松键或按其他键即停。
local held_switch, switch_timer
local function stop_switching()
    held_switch = nil
    if switch_timer then switch_timer:set_enabled(false) end
end
switch_timer = hl.timer(function()
    if not held_switch or not held_switch.held() then
        stop_switching()
        return
    end
    local result = held_switch.run()
    if result and result.ok == false then stop_switching() end
end, { timeout = 250, type = "repeat" })
switch_timer:set_enabled(false)
hl.on("input.keyboard.key", stop_switching)
hl.on("config.unload", stop_switching)

local function modifier_down(name)
    return hl.is_key_down(name .. "_L") or hl.is_key_down(name .. "_R")
end

local function bind_switch(mods, key, run, firefox_only, same_window)
    local super = mods:find("SUPER", 1, true) ~= nil
    local alt = mods:find("ALT", 1, true) ~= nil
    local shift = mods:find("SHIFT", 1, true) ~= nil
    hl.bind(mods .. " + " .. key, function()
        stop_switching()
        local window = hl.get_active_window()
        if firefox_only and (not window or window.class ~= "firefox") then
            return { ok = false }
        end
        local address = window and window.address
        local function held()
            local current = hl.get_active_window()
            return hl.is_key_down(key)
                and modifier_down("Super") == super
                and modifier_down("Alt") == alt
                and modifier_down("Shift") == shift and not modifier_down("Control")
                and (not (firefox_only or same_window) or (current and current.address == address))
        end
        local result = run()
        if not result or result.ok ~= false then
            held_switch = { run = run, held = held }
            switch_timer:set_timeout(800)
        end
        return { ok = true }
    end, { auto_consuming = true })
end

-- Win + 方向键：沿原有方向切换应用窗口。
for key, direction in pairs({ Left = "left", Right = "right", Up = "up", Down = "down" }) do
    local focus = hl.dsp.focus({ direction = direction })
    bind_switch(mainMod, key, function() return hl.dispatch(focus) end)
end

-- Firefox 标签页：复用原生 Ctrl+Tab / Ctrl+PageUp / Ctrl+PageDown。
for key, target in pairs({ Tab = "Tab", Left = "Prior", Right = "Next" }) do
    local target_key = target
    bind_switch("ALT", key, function()
        hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = "Control_L", state = "down" }))
        hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = target_key, state = "down" }))
        hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = target_key, state = "up" }))
        return hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "Control_L", state = "up" }))
    end, true)
end

-- 工作区：最近两个往返，以及按顶部列表循环全部现有工作区（包括空工作区）。
for _, spec in ipairs({
    { mainMod, "Tab", "previous" },
    { mainMod .. " + ALT", "Left", "e-1" },
    { mainMod .. " + ALT", "Right", "e+1" },
}) do
    local focus = hl.dsp.focus({ workspace = spec[3] })
    bind_switch(spec[1], spec[2], function() return hl.dispatch(focus) end)
end

-- Win+Shift 携带窗口切换工作区并跟随；长按只移动起始窗口。
for _, spec in ipairs({ { "Tab", "previous" }, { "Left", "e-1" }, { "Right", "e+1" } }) do
    local move = hl.dsp.window.move({ workspace = spec[2], follow = true })
    bind_switch(mainMod .. " + SHIFT", spec[1], function() return hl.dispatch(move) end, false, true)
end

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
