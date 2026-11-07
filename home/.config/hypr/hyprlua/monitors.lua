-- 显示器设置

-- 独显直连口：优先最高刷新率
hl.monitor({
    output = "DP-3",
    mode = "highrr",
    position = "auto",
    scale = 1.25,
})

-- 核显口：优先最高刷新率
hl.monitor({
    output = "DP-1",
    mode = "highrr",
    position = "auto",
    scale = 1.25,
})

-- 未单独匹配的显示器使用首选模式
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1.25,
})
