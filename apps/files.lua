-- /apps/files.lua  文件管理器
local UI = dofile("/os/ui.lua")
local AUTH = dofile("/os/auth.lua")

local M = {}
M.id = "files"
M.name = "文件"
M.icon = "F"
M.width = 42
M.height = 16

local function join(dir, name)
    if dir == "/" then return "/" .. name end
    return dir .. "/" .. name
end

local function parentOf(p)
    if p == "/" then return "/" end
    local q = p:match("^(.*)/[^/]+$")
    if not q or q == "" then return "/" end
    return q
end

local function locked(p)
    if p == "/startup.lua" then return true end
    return false
end

local function fmtSize(n)
    n = tonumber(n) or 0
    if n < 1024 then return n .. "B" end
    if n < 1024 * 1024 then return string.format("%.1fK", n / 1024) end
    return string.format("%.1fM", n / 1024 / 1024)
end

local function listDir(path)
    local out = {}
    local ok, names = pcall(fs.list, path)
    if not ok or type(names) ~= "table" then return out end
    for _, n in ipairs(names) do
        local full = join(path, n)
        local isDir = false
        local okd, d = pcall(fs.isDir, full)
        if okd then isDir = d and true or false end
        local size = 0
        if not isDir then
            pcall(function() size = fs.getSize(full) or 0 end)
        end
        out[#out + 1] = { name = n, full = full, dir = isDir, size = size }
    end
    table.sort(out, function(a, b)
        if a.dir ~= b.dir then return a.dir end
        local la, lb = a.name:lower(), b.name:lower()
        if la == lb then return a.name < b.name end
        return la < lb
    end)
    return out
end

local function deleteTree(p)
    local okd, d = pcall(fs.isDir, p)
    if okd and d then
        local okl, kids = pcall(fs.list, p)
        if okl and type(kids) == "table" then
            for _, k in ipairs(kids) do
                if not deleteTree(join(p, k)) then return false end
            end
        end
    end
    -- CC 1.121 的 fs.delete 成功时不返回值(失败会抛错); 旧行为返回 true
    local ok, res = pcall(fs.delete, p)
    if not ok then return false end
    if res == false then return false end
    return true
end

local function validName(name)
    if not name or name == "" then return false end
    if name == "." or name == ".." then return false end
    if name:find("[/\\]") then return false end
    for i = 1, #name do
        local b = name:byte(i)
        if b < 32 or b == 127 then return false end
    end
    return true
end

function M.new(ctx, params)
    local path = AUTH.isRoot() and "/" or "/home/user"
    if not fs.exists(path) then path = "/" end
    if type(params) == "string" and fs.exists(params) then
        local okd, d = pcall(fs.isDir, params)
        if okd and d then path = params end
    end

    local entries, sel, off = {}, 1, 0
    local listTop, listH, page, sb = 2, 1, 1, false
    local rowW = 40

    local function say(t) ctx.notify(t) end

    local function refresh(keepName)
        entries = listDir(path)
        sel = 1
        if keepName then
            for i, e in ipairs(entries) do
                if e.name == keepName then sel = i; break end
            end
        end
        if sel > #entries then sel = #entries end
        if sel < 1 then sel = 1 end
        off = 0
        ctx.setTitle("文件 " .. path)
    end
    refresh()

    local function selected()
        return entries[sel]
    end

    local function activate(e)
        if not e then return end
        if e.dir then
            path = e.full
            refresh()
        else
            local ok = pcall(ctx.openApp, "notepad", e.full)
            if not ok then say("打不开: " .. e.name) end
        end
    end

    local function deny()
        say("权限不足: 普通用户只能修改 /home/user 里的文件")
    end

    local function doNewDir()
        ctx.prompt("新建文件夹", "", function(name)
            if not validName(name) then say("名字不合法"); return end
            local full = join(path, name)
            if not AUTH.canWrite(full) then deny(); return end
            if fs.exists(full) then say("已经存在: " .. name); return end
            local ok = pcall(fs.makeDir, full)
            if ok then
                refresh(name)
                say("已新建文件夹: " .. name)
            else
                say("创建失败")
            end
        end)
    end

    local function doNewFile()
        ctx.prompt("新建文件", "", function(name)
            if not validName(name) then say("名字不合法"); return end
            local full = join(path, name)
            if not AUTH.canWrite(full) then deny(); return end
            if fs.exists(full) then say("已经存在: " .. name); return end
            local ok, res = pcall(function()
                local h = fs.open(full, "w")
                if not h then return false end
                h.close()
                return true
            end)
            if ok and res then
                refresh(name)
                say("已新建文件: " .. name)
                ctx.openApp("notepad", full)
            else
                say("创建失败")
            end
        end)
    end

    local function doRename()
        local e = selected()
        if not e then return end
        if locked(e.full) then say("受保护, 不能改名"); return end
        if not AUTH.canDelete(e.full) then say("权限不足: 普通用户只能修改 /home/user 里的文件"); return end
        ctx.prompt("重命名", e.name, function(name)
            if name == e.name then return end
            if not validName(name) then say("名字不合法"); return end
            local to = join(path, name)
            if not AUTH.canWrite(to) then say("权限不足: 普通用户只能修改 /home/user 里的文件"); return end
            if fs.exists(to) then say("已经存在: " .. name); return end
            -- fs.move 成功时同样不返回值, 失败才抛错
            local ok, res = pcall(fs.move, e.full, to)
            if ok and res ~= false then
                refresh(name)
                say("已改名: " .. name)
            else
                say("改名失败")
            end
        end)
    end

    local function doDelete()
        local e = selected()
        if not e then return end
        if locked(e.full) then say("受保护, 不能删除"); return end
        if not AUTH.canDelete(e.full) then say("权限不足: 普通用户只能删除 /home/user 里的文件"); return end
        local what = e.dir and ("文件夹 " .. e.name .. " 及里面所有内容") or e.name
        if e.full == "/os" then
            ctx.confirm("删除系统文件夹 /os? 删除后 LomsOS 将无法启动!", function()
                if locked(e.full) then return end
                if not AUTH.canDelete(e.full) then return end
                if deleteTree(e.full) then
                    refresh()
                    say("已删除系统文件夹 /os (需要重新安装才能启动)")
                else
                    say("删除失败")
                end
            end)
            return
        end
        ctx.confirm("删除 " .. what .. " ?", function()
            if locked(e.full) then return end
            if not AUTH.canDelete(e.full) then return end
            if deleteTree(e.full) then
                refresh()
                say("已删除: " .. e.name)
            else
                say("删除失败")
            end
        end)
    end

    local function draw(gfx)
        local w, h = gfx.w, gfx.h
        if w < 4 or h < 4 then return end
        gfx.clear(colors.black)
        -- 第 1 行: 路径
        gfx.pad(1, 1, w, " " .. path, colors.yellow, colors.black)
        -- 列表区
        listTop = 2
        local tiny = (h <= 6)
        listH = math.max(1, h - (tiny and 2 or 3))
        page = listH
        sb = #entries > listH
        rowW = w - (sb and 1 or 0)
        if sel < off + 1 then off = sel - 1 end
        if sel > off + listH then off = sel - listH end
        if off < 0 then off = 0 end
        for i = 1, listH do
            local idx = off + i
            local e = entries[idx]
            local y = listTop + i - 1
            if e then
                local isSel = (idx == sel)
                local bg = isSel and colors.lightBlue or colors.black
                local sizeS = e.dir and "" or fmtSize(e.size)
                local sizeW = UI.clen(sizeS)
                local nameW = rowW - 2 - (sizeW > 0 and (sizeW + 1) or 0)
                if nameW < 1 then nameW = 1 end
                gfx.pad(1, y, 2, e.dir and "D " or "  ", colors.cyan, bg)
                gfx.pad(3, y, nameW, e.name, colors.white, bg)
                if sizeW > 0 then
                    local sx = rowW - sizeW + 1
                    if sx >= 3 + nameW then
                        gfx.pad(sx, y, sizeW, sizeS, colors.lightGray, bg)
                    end
                end
            else
                gfx.pad(1, y, rowW, "", colors.white, colors.black)
            end
        end
        -- 滚动条
        if sb then
            local trackH = listH
            local thumbH = math.max(1, math.floor(trackH * listH / #entries))
            local maxOff = #entries - listH
            local thumbTop = 0
            if maxOff > 0 then
                thumbTop = math.floor((off / maxOff) * (trackH - thumbH) + 0.5)
            end
            for i = 0, trackH - 1 do
                local on = (i >= thumbTop and i < thumbTop + thumbH)
                gfx.pad(w, listTop + i, 1, " ", colors.white, on and colors.lightGray or colors.gray)
            end
        end
        -- 状态行 (h-1)
        local st = " [" .. AUTH.username() .. "] 共 " .. #entries .. " 项"
        local e = entries[sel]
        if e then
            st = st .. " · " .. (e.dir and (e.name .. "/") or (e.name .. "  " .. fmtSize(e.size)))
        end
        if not tiny then
            gfx.pad(1, h - 1, w, st, colors.lightGray, colors.black)
        end
        -- 底部按钮
        local names = {
            { full = "上", short = "^", act = "up", bg = colors.lime, fg = colors.black },
            { full = "新文件夹", short = "+D", act = "newdir", bg = colors.lime, fg = colors.black },
            { full = "新文件", short = "+F", act = "newfile", bg = colors.lime, fg = colors.black },
            { full = "改名", short = "R", act = "rename", bg = colors.yellow, fg = colors.black },
            { full = "删除", short = "X", act = "delete", bg = colors.red, fg = colors.white },
        }
        local function total(useShort)
            local t = 0
            for i, b in ipairs(names) do
                local lb = useShort and b.short or b.full
                t = t + UI.clen("[" .. lb .. "]") + (i > 1 and 1 or 0)
            end
            return t
        end
        local useShort = total(false) > w
        local x = 1
        for _, b in ipairs(names) do
            local lb = useShort and b.short or b.full
            local need = UI.clen("[" .. lb .. "]")
            if x + need - 1 <= w then
                gfx.button(x, h, lb, b.bg, b.fg, b.act)
                x = x + need + 1
            end
        end
    end

    local function touch(gx, gy)
        if gy >= listTop and gy <= listTop + listH - 1 then
            if sb and gx > rowW then
                -- 点滚动条: 按位置跳
                local trackH = listH
                local maxOff = math.max(0, #entries - listH)
                local rel = (gy - listTop) / math.max(1, trackH - 1)
                if rel < 0 then rel = 0 elseif rel > 1 then rel = 1 end
                off = math.floor(rel * maxOff + 0.5)
                return
            end
            local idx = off + (gy - listTop) + 1
            local e = entries[idx]
            if e then
                if idx == sel then
                    activate(e)
                else
                    sel = idx
                end
            end
        end
    end

    local function key(k)
        if k == keys.up then
            sel = math.max(1, sel - 1)
        elseif k == keys.down then
            sel = math.min(math.max(1, #entries), sel + 1)
        elseif k == keys.pageUp then
            sel = math.max(1, sel - page)
        elseif k == keys.pageDown then
            sel = math.min(math.max(1, #entries), sel + page)
        elseif k == keys.home then
            sel = 1
        elseif k == keys["end"] then
            sel = math.max(1, #entries)
        elseif k == keys.enter or k == keys.numPadEnter then
            activate(entries[sel])
        elseif k == keys.backspace then
            path = parentOf(path)
            refresh()
        elseif k == keys.delete then
            doDelete()
        elseif k == keys.f2 then
            doRename()
        elseif k == keys.r then
            refresh(selected() and selected().name)
        end
    end

    local function action(a)
        if a == "up" then
            path = parentOf(path)
            refresh()
        elseif a == "newdir" then
            doNewDir()
        elseif a == "newfile" then
            doNewFile()
        elseif a == "rename" then
            doRename()
        elseif a == "delete" then
            doDelete()
        end
    end

    return {
        title = "文件 " .. path,
        draw = draw,
        touch = touch,
        action = action,
        key = key,
    }
end

return M
