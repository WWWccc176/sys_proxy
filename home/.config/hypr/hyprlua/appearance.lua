-- 外观、模糊、阴影与动画

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 5,
        border_size = 1,
        col = {
            active_border = {
                colors = { "rgba(cba6f7ee)", "rgba(f5c2e7ee)" },
                angle = 45,
            },
            inactive_border = "rgba(595959aa)",
        },
        layout = "dwindle",
    },
    dwindle = { preserve_split = true, precise_mouse_move = true },

    decoration = {
        rounding = 1,
        blur = {
            enabled = true,
            size = 7,
            passes = 2,
            new_optimizations = true,
        },
        shadow = {
            enabled = true,
            range = 15,
            render_power = 3,
            color = "rgba(1a1a1aee)",
        },
    },

    animations = {
        enabled = true,
    },
})

-- 原 myBezier：0.05, 0.9, 0.1, 1.03
hl.curve("myBezier", {
    type = "bezier",
    points = {
        { 0.05, 0.9 },
        { 0.1, 1.03 },
    },
})

hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "myBezier" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 7, bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "default" })
