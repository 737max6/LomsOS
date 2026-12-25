-- /os/apps.lua   应用注册表: 扫描 /apps 下的 *.lua (下划线开头的忽略)
local M = { list = {} }

function M.loadAll()
    local list = {}
    local ok, names = pcall(fs.list, "/apps")
    if ok and type(names) == "table" then
        local sorted = {}
        for _, n in ipairs(names) do
            if n:sub(1, 1) ~= "_" and n:match("%.lua$") then
                sorted[#sorted + 1] = n
            end
        end
        table.sort(sorted)
        for _, n in ipairs(sorted) do
            local path = "/apps/" .. n
            local ok2, mod = pcall(dofile, path)
            local err = nil
            if not ok2 then
                err = tostring(mod)
                mod = nil
            elseif type(mod) ~= "table" then
                err = "返回值不是表"
                mod = nil
            end
            local id
            if mod and mod.id then
                id = tostring(mod.id)
            else
                id = (n:gsub("%.lua$", ""))
            end
            list[#list + 1] = {
                id = id,
                name = (mod and mod.name) or id,
                icon = (mod and mod.icon) or "?",
                path = path,
                mod = mod,
                err = err,
            }
        end
    end
    table.sort(list, function(a, b)
        local an, bn = tostring(a.name), tostring(b.name)
        if an == bn then return a.id < b.id end
        return an < bn
    end)
    M.list = list
    return list
end

function M.find(id)
    for _, e in ipairs(M.list) do
        if e.id == id then return e end
    end
    return nil
end

return M
