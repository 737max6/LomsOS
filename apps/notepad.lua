-- /apps/notepad.lua  记事本 (查看/编辑文本文件)
local UI = dofile("/os/ui.lua")
local AUTH = dofile("/os/auth.lua")

local M = {}
M.id = "notepad"
M.name = "记事本"
M.icon = "E"
M.width = 42
M.height = 16

local function splitLines(txt)
    local lines = {}
    txt = txt or ""
    local pos = 1
    while true do
        local nl = txt:find("\n", pos, true)
        local line
        if nl then line = txt:sub(pos, nl - 1) else line = txt:sub(pos) end
        line = line:gsub("\r$", "")
        lines[#lines + 1] = line
        if not nl then break end
        pos = nl + 1
    end
    return lines
end

-- n 个字符之后, 在 s 里的字节位置 (1-based)
local function byteOfChar(s, n)
    local i = 1
    for _ = 1, n do
        local cp, len = UI.decodeAt(s, i)
        if not cp then break end
        i = i + len
    end
    return i
end

local function insertAt(s, col, ch)
    local b = byteOfChar(s, col)
    return s:sub(1, b - 1) .. ch .. s:sub(b)
end

local function removeAt(s, col)
    local b = byteOfChar(s, col)
    local cp, len = UI.decodeAt(s, b)
    if not cp then return s end
    return s:sub(1, b - 1) .. s:sub(b + len)
end

local function charAt(s, col)
    local b = byteOfChar(s, col)
    local cp, len = UI.decodeAt(s, b)
    if not cp then return nil end
    return s:sub(b, b + len - 1)
end

function M.new(ctx, params)
    local path = nil
    local lines = { "" }
    local changed = false
    local top = 1
    local curLine, curCol = 1, 0
    local contentH = 8

    local function updateTitle()
        ctx.setTitle((changed and "*" or "") .. (path or "未命名"))
    end

    if type(params) == "string" and params ~= "" then
        local ok, txt = pcall(function()
            if not fs.exists(params) then return nil end
            local h = fs.open(params, "r")
            if not h then return nil end
            local t = h.readAll() or ""
            h.close()
            return t
        end)
        if ok and txt ~= nil then
            path = params
            lines = splitLines(txt)
        else
            ctx.notify("读不到文件: " .. tostring(params))
        end
    end
    updateTitle()

    local function clampCur()
        if curLine < 1 then curLine = 1 end
        if curLine > #lines then curLine = #lines end
        local n = UI.nchars(lines[curLine])
        if curCol < 0 then curCol = 0 end
        if curCol > n then curCol = n end
    end

    local function ins(ch)
        lines[curLine] = insertAt(lines[curLine], curCol, ch)
        curCol = curCol + 1
        changed = true
        updateTitle()
    end

    local function newline()
        local l = lines[curLine]
        local b = byteOfChar(l, curCol)
        local left, right = l:sub(1, b - 1), l:sub(b)
        lines[curLine] = left
        table.insert(lines, curLine + 1, right)
        curLine = curLine + 1
        curCol = 0
        changed = true
        updateTitle()
    end

    local function backspace()
        if curCol > 0 then
            lines[curLine] = removeAt(lines[curLine], curCol - 1)
            curCol = curCol - 1
        elseif curLine > 1 then
            local prev = lines[curLine - 1]
            lines[curLine - 1] = prev .. lines[curLine]
            table.remove(lines, curLine)
            curLine = curLine - 1
            curCol = UI.nchars(prev)
        else
            return
        end
        changed = true
        updateTitle()
    end

    local function del()
        local n = UI.nchars(lines[curLine])
        if curCol < n then
            lines[curLine] = removeAt(lines[curLine], curCol)
        elseif curLine < #lines then
            lines[curLine] = lines[curLine] .. lines[curLine + 1]
            table.remove(lines, curLine + 1)
        else
            return
        end
        changed = true
        updateTitle()
    end

    local function defaultSavePath()
        if AUTH.isRoot() then return "/notes.txt" end
        return AUTH.HOME.user .. "/notes.txt"
    end

    local save
    save = function()
        if not path then
            ctx.prompt("保存到哪个文件?", defaultSavePath(), function(name)
                if not name or name == "" then return end
                if name:sub(1, 1) ~= "/" then name = "/" .. name end
                path = name
                updateTitle()
                save()
            end)
            return
        end
        if not AUTH.canWrite(path) then
            ctx.notify("权限不足: 普通用户只能保存到 /home/user")
            return
        end
        local ok, res = pcall(function()
            local h = fs.open(path, "w")
            if not h then return false end
            h.write(table.concat(lines, "\n"))
            h.close()
            return true
        end)
        if ok and res then
            changed = false
            updateTitle()
            ctx.notify("已保存: " .. path)
        else
            ctx.notify("保存失败: " .. tostring(path))
        end
    end

    local function colFromCell(line, cell)
        local i, cells, chars = 1, 0, 0
        while i <= #line do
            local cp, len = UI.decodeAt(line, i)
            if not cp then break end
            local cw = UI.isWide(cp) and 2 or 1
            if cells + cw > cell then break end
            cells = cells + cw
            chars = chars + 1
            i = i + len
        end
        return chars
    end

    local function draw(gfx)
        local w, h = gfx.w, gfx.h
        if h < 3 then return end
        gfx.clear(colors.black)
        contentH = math.max(1, h - 1)
        if curLine < top then top = curLine end
        if curLine >= top + contentH then top = curLine - contentH + 1 end
        if top > #lines then top = math.max(1, #lines) end
        if top < 1 then top = 1 end
        for i = 0, contentH - 1 do
            local line = lines[top + i]
            if line then
                gfx.pad(1, i + 1, w, line, colors.white, colors.black)
            end
        end
        if curLine >= top and curLine < top + contentH then
            local line = lines[curLine] or ""
            local b = byteOfChar(line, curCol)
            local cx = UI.clen(line:sub(1, b - 1)) + 1
            local y = curLine - top + 1
            if cx <= w then
                local ch = charAt(line, curCol)
                if not ch then
                    gfx.put(cx, y, " ", colors.black, colors.white)
                else
                    local cp = UI.decodeAt(ch, 1)
                    local cw = (cp and UI.isWide(cp)) and 2 or 1
                    gfx.put(cx, y, ch, colors.black, colors.white)
                    if cw == 2 and cx + 1 <= w then
                        gfx.put(cx + 1, y, " ", colors.black, colors.white)
                    end
                end
            end
        end
        -- 底部按钮行
        local x = 1
        x = x + gfx.button(1, h, "保存", colors.lime, colors.black, "save") + 1
        if x + 6 <= w then
            x = x + gfx.button(x, h, "另存", colors.cyan, colors.black, "saveas") + 1
        end
        local info = string.format("行 %d 列 %d", curLine, curCol + 1)
        local iw = UI.clen(info)
        if x + iw <= w then
            gfx.pad(w - iw + 1, h, iw, info, colors.lightGray, colors.black)
        end
    end

    local function touch(gx, gy)
        if gy >= 1 and gy <= contentH then
            local ln = top + gy - 1
            if lines[ln] then
                curLine = ln
                curCol = colFromCell(lines[ln], gx - 1)
            end
        end
    end

    local function action(a)
        if a == "save" then
            save()
        elseif a == "saveas" then
            ctx.prompt("另存为", path or defaultSavePath(), function(name)
                if not name or name == "" then return end
                if name:sub(1, 1) ~= "/" then name = "/" .. name end
                path = name
                updateTitle()
                save()
            end)
        end
    end

    local function key(k)
        if k == keys.left then
            if curCol > 0 then
                curCol = curCol - 1
            elseif curLine > 1 then
                curLine = curLine - 1
                curCol = UI.nchars(lines[curLine])
            end
        elseif k == keys.right then
            local n = UI.nchars(lines[curLine])
            if curCol < n then
                curCol = curCol + 1
            elseif curLine < #lines then
                curLine = curLine + 1
                curCol = 0
            end
        elseif k == keys.up then
            curLine = math.max(1, curLine - 1)
            clampCur()
        elseif k == keys.down then
            curLine = math.min(#lines, curLine + 1)
            clampCur()
        elseif k == keys.home then
            curCol = 0
        elseif k == keys["end"] then
            curCol = UI.nchars(lines[curLine])
        elseif k == keys.pageUp then
            curLine = math.max(1, curLine - contentH)
            clampCur()
        elseif k == keys.pageDown then
            curLine = math.min(#lines, curLine + contentH)
            clampCur()
        elseif k == keys.enter or k == keys.numPadEnter then
            newline()
        elseif k == keys.backspace then
            backspace()
        elseif k == keys.delete then
            del()
        elseif k == keys.tab then
            ins("  ")
        elseif k == keys.f2 then
            save()
        end
    end

    local function onChar(c)
        if not c or c == "" then return end
        local b = c:byte(1)
        if b < 0x20 or b == 0x7F then return end
        ins(c)
    end

    local function onClose()
        if not changed then return nil end
        ctx.confirm("有未保存的修改, 仍要关闭?", function()
            changed = false
            ctx.forceClose()
        end)
        return false
    end

    return {
        title = (changed and "*" or "") .. (path or "未命名"),
        draw = draw,
        touch = touch,
        action = action,
        key = key,
        char = onChar,
        onClose = onClose,
    }
end

return M
