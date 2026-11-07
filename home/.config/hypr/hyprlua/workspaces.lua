-- 保持工作区 1-9 存在，即使暂时没有窗口

for workspace = 1, 9 do
    hl.workspace_rule({
        workspace = tostring(workspace),
        persistent = true,
    })
end
