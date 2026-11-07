-- 会话自启动

hl.on("hyprland.start", function()
    hl.exec_cmd("hypridle")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("$HOME/.config/waybar/local-fix/waybar")
    hl.exec_cmd("swaync")
    hl.exec_cmd("fcitx5 -d")

    -- 如需网络托盘图标，可取消下一行注释：
    -- hl.exec_cmd("nm-applet --indicator")

    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("kanshi")
    hl.exec_cmd("wl-paste --type text --watch cliphist store -max-items 1500")
end)

-- Restore NumLock on startup and save changes without intercepting the key.
local numlock_path = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr/numlock"
local numlock_leds = {}
local led_paths = io.popen("printf '%s\\n' /sys/class/leds/*::numlock/brightness")
if led_paths then
    for path in led_paths:lines() do
        table.insert(numlock_leds, path)
    end
    led_paths:close()
end

local function read_numlock()
    for _, path in ipairs(numlock_leds) do
        local file = io.open(path, "r")
        if file then
            local state = file:read("*l")
            file:close()
            if state == "0" or state == "1" then
                return state
            end
        end
    end
end

local saved_numlock
local state_file = io.open(numlock_path, "r")
if state_file then
    saved_numlock = state_file:read("*l")
    state_file:close()
end
hl.config({ input = { numlock_by_default = saved_numlock == "1" } })

local function save_numlock()
    local state = read_numlock()
    if state and state ~= saved_numlock then
        local file = io.open(numlock_path, "w")
        if file then
            file:write(state, "\n")
            file:close()
            saved_numlock = state
        end
    end
end

hl.on("input.keyboard.key", function(keycode, _, state)
    if keycode == 77 and state == 0 then
        hl.timer(save_numlock, { timeout = 50, type = "oneshot" })
    end
end)
hl.on("hyprland.shutdown", save_numlock)
