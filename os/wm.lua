-- /os/wm.lua   LomsOS · 窗口管理器 / 任务栏 / 开始菜单 / 对话框
local UI = dofile("/os/ui.lua")
local AUTH = dofile("/os/auth.lua")

local M = {}

local S, FB, REG, CFG
local W = {
    windows = {}, nextId = 0, focus = nil,
    startOpen = false, startSel = 1,
    drag = nil, modal = nil, status = nil, ctrl = false,
    barHits = {}, desHits = {}, menuHits = {}, modalHits = {},
}

-- 1.121 的 keys 里没有 escape, 兜底用 256
local KEY_ESC = keys.escape or 256

-- ====================== 基础辅助 ======================
local function hitTest(hits, x, y)
    if not hits then return nil end
    for i = #hits, 1, -1 do
        local h = hits[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then
            return h.a
        end
    end
    return nil
end

local function moveWindow(win, nx, ny)
    if win.max then return end
    local maxX = math.max(1, S.w - win.w + 1)
    local maxY = math.max(1, S.h - win.h)
    win.x = math.max(1, math.min(maxX, nx))
    win.y = math.max(1, math.min(maxY, ny))
end

local function focusWin(win)
    if not win then W.focus = nil; return end
    for i, w in ipairs(W.windows) do
        if w == win then
            table.remove(W.windows, i)
            break
        end
    end
    W.windows[#W.windows + 1] = win
    win.hidden = false
    W.focus = win
end

local function topVisible()
    for i = #W.windows, 1, -1 do
        if not W.windows[i].hidden then return W.windows[i] end
    end
    return nil
end

local function findWin(id)
    for _, w in ipairs(W.windows) do
        if w.id == id then return w end
    end
    return nil
end

-- 最小化: 隐藏窗口, 焦点给下一个可见窗口
local function minimizeWin(win)
    if not win then return end
    win.hidden = true
    if W.focus == win then W.focus = topVisible() end
    if W.drag and W.drag.win == win then W.drag = nil end
end

-- 最大化 / 还原: 最大化 = 占满任务栏以上的整个桌面
local function maximizeWin(win)
    if not win then return end
    if win.max then
        local r = win.rect
        win.max = false
        if r then
            win.w = math.min(r.w, math.max(12, S.w - 2))
            win.h = math.min(r.h, math.max(6, S.h - 3))
            moveWindow(win, r.x, r.y)
        end
        win.rect = nil
    else
        win.rect = { x = win.x, y = win.y, w = win.w, h = win.h }
        win.max = true
        win.x, win.y = 1, 1
        win.w = S.w
        win.h = S.h - 1
    end
    if W.drag and W.drag.win == win then W.drag = nil end
end

local function notify(text)
    W.status = { text = tostring(text), ttl = 3 }
end
M.notify = notify

local function modalClose(result)
    local m = W.modal
    W.modal = nil
    W.modalHits = nil
    if not m then return end
    if m.kind == "prompt" then
        if result ~= false and m.cb then
            local ok, err = pcall(m.cb, result)
            if not ok then notify("出错: " .. tostring(err)) end
        end
    elseif m.kind == "confirm" then
        if result and m.onYes then
            local ok, err = pcall(m.onYes)
            if not ok then notify("出错: " .. tostring(err)) end
        end
    elseif m.kind == "login" then
        if m.cb then
            local ok, err = pcall(m.cb, result and result or nil)
            if not ok then notify("出错: " .. tostring(err)) end
        end
    end
end

-- ---------- 登录框 (root / user) ----------
local function loginAttempt(m)
    local u = m.user
    if u == "root" and not AUTH.hasPassword("root") then
        m.err = "root 未设密码, 请用 sudo 切换"
        m.text = ""
        return
    end
    if AUTH.hasPassword(u) and not AUTH.checkPassword(u, m.text or "") then
        m.err = "密码错误"
        m.text = ""
        return
    end
    W.modal = nil
    W.modalHits = nil
    AUTH.setUser(u)
    if m.cb then
        local ok, err = pcall(m.cb, u)
        if not ok then notify("出错: " .. tostring(err)) end
    end
end

function M.login(canCancel, cb)
    W.modal = {
        kind = "login",
        user = "user",
        text = "",
        canCancel = canCancel,
        cb = cb,
        err = nil,
    }
    W.modalHits = nil
end

-- 开始菜单底部的两个电源项
local MENU_SPECIAL = {
    { label = "关机", act = "shutdown" },
    { label = "重启", act = "reboot" },
}

local function menuCount()
    return #(REG and REG.list or {}) + #MENU_SPECIAL
end

-- 关机/重启前先确认
local function powerAction(kind)
    local label = (kind == "shutdown") and "关机" or "重启"
    W.modal = {
        kind = "confirm", title = label, text = "确定要" .. label .. "吗?",
        onYes = function()
            if kind == "shutdown" then
                if os.shutdown then os.shutdown() end
            else
                if os.reboot then os.reboot() end
            end
        end,
    }
    W.modalHits = nil
end

local function makeCtx(win)
    local ctx = {}
    function ctx.close() M.close(win) end
    function ctx.forceClose() M.close(win, true) end
    function ctx.setTitle(t)
        if t then win.title = tostring(t) end
    end
    function ctx.openApp(id, params) return M.openApp(id, params) end
    function ctx.prompt(title, initial, cb, secret)
        W.modal = { kind = "prompt", title = title or "输入", text = tostring(initial or ""), cb = cb, secret = secret }
        W.modalHits = nil
    end
    function ctx.confirm(text, onYes)
        W.modal = { kind = "confirm", title = "确认", text = tostring(text or ""), onYes = onYes }
        W.modalHits = nil
    end
    function ctx.logout()
        M.login(true, function(u)
            if u then notify("已切换为: " .. tostring(u)) end
        end)
    end
    function ctx.notify(t) notify(t) end
    ctx.lang = (CFG and CFG.lang) or "zh"
    return ctx
end

-- ====================== 生命周期 ======================
function M.init(screen, registry, cfg)
    S, REG, CFG = screen, registry, cfg
    FB = UI.newFramebuffer(S.w, S.h)
    W.windows, W.nextId, W.focus = {}, 0, nil
    W.startOpen, W.startSel = false, 1
    W.drag, W.modal, W.status = nil, nil, nil
    W.ctrl = false
    W.barHits, W.desHits, W.menuHits, W.modalHits = {}, {}, {}, {}
end

function M.resize(w, h)
    if w < 4 or h < 4 then return end
    S.w, S.h = w, h
    FB = UI.newFramebuffer(w, h)
    for _, win in ipairs(W.windows) do
        if win.max then
            win.x, win.y = 1, 1
            win.w = w
            win.h = h - 1
        else
            win.w = math.min(win.w, math.max(12, w - 2))
            win.h = math.min(win.h, math.max(6, h - 3))
            moveWindow(win, win.x, win.y)
        end
    end
    W.startOpen = false
    W.drag = nil
end

function M.openApp(id, params)
    local entry = REG.find(id)
    if not entry then
        notify("找不到应用: " .. tostring(id))
        return nil
    end
    if not entry.mod then
        notify("应用加载失败: " .. tostring(entry.name))
        return nil
    end

    W.nextId = W.nextId + 1
    local win = {
        id = W.nextId, entry = entry, mod = entry.mod, inst = nil, ctx = nil,
        title = entry.name or id, x = 1, y = 1, w = 20, h = 10,
        hits = {}, gfx = nil, hidden = false, err = nil, max = false, rect = nil,
    }
    win.ctx = makeCtx(win)

    local okNew, inst = pcall(entry.mod.new, win.ctx, params)
    if not okNew then
        notify("打开失败: " .. tostring(inst))
        return nil
    end
    win.inst = inst
    if type(inst) == "table" and inst.title then win.title = tostring(inst.title) end

    local ww = tonumber(entry.mod.width) or 42
    local hh = tonumber(entry.mod.height) or 16
    win.w = math.min(ww, math.max(12, S.w - 2))
    win.h = math.min(hh, math.max(6, S.h - 3))
    local off = ((W.nextId - 1) % 4) * 2
    moveWindow(win, 2 + off, 1 + off)
    W.windows[#W.windows + 1] = win
    W.focus = win
    W.startOpen = false
    return win
end

function M.close(win, force)
    if not win then return end
    if not force and type(win.inst) == "table" and win.inst.onClose then
        local okC, allow = pcall(win.inst.onClose)
        if okC and allow == false then return end
    end
    if type(win.inst) == "table" and win.inst.close then
        pcall(win.inst.close)
    end
    for i, w in ipairs(W.windows) do
        if w == win then
            table.remove(W.windows, i)
            break
        end
    end
    if W.focus == win then
        W.focus = topVisible()
    end
    if W.drag and W.drag.win == win then W.drag = nil end
end

-- ====================== 绘制 ======================
local function desktopApps()
    local out = {}
    for _, app in ipairs(REG.list or {}) do
        if app.mod and app.mod.desktop ~= false then out[#out + 1] = app end
    end
    return out
end

local function drawDesktop()
    local apps = desktopApps()
    local hits = {}
    local listH = S.h - 1
    local colW = 10
    local rowsPerCol = math.max(1, math.floor(listH / 3))
    for i, app in ipairs(apps) do
        local col = math.floor((i - 1) / rowsPerCol)
        local row = (i - 1) % rowsPerCol
        local bx = 1 + col * colW
        local by = 1 + row * 3
        if bx + colW - 1 > S.w or by + 1 > listH then break end
        local icon = app.icon or "?"
        local tile = "[" .. UI.trunc(icon, 2) .. "]"
        local tw = UI.clen(tile)
        FB.put(bx + math.floor((colW - tw) / 2), by, tile, colors.black, colors.lightBlue)
        local name = UI.trunc(app.name or app.id, colW - 2)
        local nw = UI.clen(name)
        FB.put(bx + math.floor((colW - nw) / 2), by + 1, name, colors.white, colors.blue)
        hits[#hits + 1] = { x = bx, y = by, w = colW, h = 2, a = "app:" .. app.id }
    end
    W.desHits = hits
end

local function drawWindow(win)
    local x, y, w, h = win.x, win.y, win.w, win.h
    local focused = (W.focus == win)
    local dragging = (W.drag and W.drag.win == win)
    -- 外框: 聚焦青色 / 未聚焦灰色 / 拖动时橙色
    local frameBg = dragging and colors.orange or (focused and colors.cyan or colors.gray)
    FB.rect(x, y, w, h, colors.white, frameBg)
    -- 标题栏
    local tbBg = dragging and colors.orange or (focused and colors.cyan or colors.gray)
    local tbFg = (focused or dragging) and colors.black or colors.white
    FB.rect(x, y, w, 1, colors.white, tbBg)
    local minX = x + w - 9
    local maxX = x + w - 6
    local closeX = x + w - 3
    local titleMax = minX - x - 2
    if titleMax < 1 then titleMax = 1 end
    local titleStr = win.title or ""
    if dragging then titleStr = "移动: " .. titleStr end
    FB.put(x + 1, y, " " .. UI.trunc(titleStr, titleMax), tbFg, tbBg)
    FB.put(minX, y, "[-]", colors.black, colors.lightBlue)
    FB.put(maxX, y, win.max and "[=]" or "[+]", colors.black, colors.lightBlue)
    FB.put(closeX, y, "[x]", colors.white, colors.red)

    local gx, gy, gw, gh = x + 1, y + 1, w - 2, h - 2
    if gw > 0 and gh > 0 then
        local g = UI.newGfx(FB, gx, gy, gw, gh)
        g.clear(colors.black)
        if win.err then
            g.pad(1, 1, gw, "应用出错:", colors.red, colors.black)
            local rest = tostring(win.err)
            local row = 2
            while rest ~= "" and row <= gh do
                local chunk = UI.trunc(rest, gw)
                g.pad(1, row, gw, chunk, colors.red, colors.black)
                rest = rest:sub(#chunk + 1)
                row = row + 1
            end
        elseif win.inst and win.inst.draw then
            local okD, err = pcall(win.inst.draw, g)
            if not okD then win.err = tostring(err) end
        end
        win.gfx = g
        win.hits = g.hits
    else
        win.gfx = nil
        win.hits = {}
    end
end

local function drawTaskbar()
    local y = S.h
    FB.rect(1, y, S.w, 1, colors.white, colors.gray)
    local hits = {}
    local sw = FB.put(1, y, "[菜单]", colors.black, colors.orange)
    hits[#hits + 1] = { x = 1, y = y, w = sw, h = 1, a = "start" }
    local x = sw + 2

    local clock = os.date("%H:%M")
    local cw = #clock
    if S.w - cw + 1 >= x then
        FB.put(S.w - cw + 1, y, clock, colors.white, colors.gray)
    end
    local rightLimit = S.w - cw - 1
    if W.status then
        local avail = rightLimit - x - 1
        if avail > 4 then
            local st = UI.trunc(W.status.text, avail)
            local sw2 = UI.clen(st)
            if sw2 > 0 then
                FB.put(rightLimit - sw2 + 1, y, st, colors.yellow, colors.gray)
                rightLimit = rightLimit - sw2 - 2
            end
        end
    end

    for _, win in ipairs(W.windows) do
        local label = UI.trunc(win.title or win.entry.name or "?", 10)
        local disp = " " .. label .. " "
        local ww = UI.clen(disp)
        if x + ww - 1 > rightLimit then break end
        local focused = (win == W.focus and not win.hidden)
        local bg = focused and colors.blue or colors.lightGray
        local fg = focused and colors.white or colors.black
        FB.put(x, y, disp, fg, bg)
        hits[#hits + 1] = { x = x, y = y, w = ww, h = 1, a = "win:" .. win.id }
        x = x + ww + 1
    end
    W.barHits = hits
end

local function menuGeometry()
    local n = menuCount()
    local mh = math.min(n + 3, math.max(3, S.h - 2))
    local mw = math.min(26, S.w)
    local mx = 1
    local my = S.h - mh
    if my < 1 then my = 1 end
    return mx, my, mw, mh
end

local function drawStartMenu()
    local mx, my, mw, mh = menuGeometry()
    FB.rect(mx, my, mw, mh, colors.white, colors.gray)
    FB.rect(mx + 1, my + 1, mw - 2, mh - 2, colors.white, colors.black)
    FB.put(mx + 2, my + 1, UI.trunc("应用 · " .. AUTH.username(), mw - 4), colors.cyan, colors.black)
    local hits = {}
    local list = REG.list or {}
    local rows = mh - 3
    local total = #list + #MENU_SPECIAL
    for i = 1, math.min(total, rows) do
        local y = my + 1 + i
        local sel = (i == W.startSel)
        local bg = sel and colors.blue or colors.black
        local fg = sel and colors.white or colors.lightGray
        local line, act
        if i <= #list then
            local app = list[i]
            line = " " .. (app.icon or "?") .. " " .. (app.name or app.id)
            act = "app:" .. i
        else
            local sp = MENU_SPECIAL[i - #list]
            line = "  " .. sp.label
            act = sp.act
            if not sel then
                fg = (sp.act == "shutdown") and colors.red or colors.cyan
            end
        end
        FB.put(mx + 1, y, UI.trunc(line, mw - 2), fg, bg)
        hits[#hits + 1] = { x = mx + 1, y = y, w = mw - 2, h = 1, a = act }
    end
    W.menuHits = hits
end

local function modalGeometry()
    local m = W.modal
    local need = math.max(24, UI.clen(m.title or "") + 4, UI.clen(m.text or "") + 4)
    local mw = math.min(need, math.max(12, S.w - 2))
    if mw > S.w then mw = S.w end
    local mh = (m.kind == "login") and 6 or 5
    if S.h < 8 then mh = math.max(4, math.min(mh, S.h - 1)) end
    local mx = math.max(1, math.floor((S.w - mw) / 2) + 1)
    local my = math.max(1, math.floor((S.h - 1 - mh) / 2) + 1)
    return mx, my, mw, mh
end

local function drawModal()
    local m = W.modal
    local mx, my, mw, mh = modalGeometry()
    FB.rect(mx, my, mw, mh, colors.white, colors.gray)
    FB.rect(mx, my, mw, 1, colors.white, colors.blue)
    FB.put(mx + 1, my, " " .. UI.trunc(m.title or "", mw - 2), colors.white, colors.blue)
    local by = my + 1

    if m.kind == "login" then
        local hits = {}
        local bx = mx + 2
        for _, uname in ipairs({ "root", "user" }) do
            local label = "[" .. uname .. "]"
            local ww = UI.clen(label)
            local sel = (m.user == uname)
            FB.put(bx, by, label, sel and colors.black or colors.white, sel and colors.lime or colors.gray)
            hits[#hits + 1] = { x = bx, y = by, w = ww, h = 1, a = "login_user:" .. uname }
            bx = bx + ww + 1
        end
        local py = my + 2
        local pwText
        if AUTH.hasPassword(m.user) then
            pwText = "密码: " .. string.rep("*", UI.nchars(m.text or ""))
        else
            pwText = "(无需密码, 直接登录)"
        end
        local clip = { mx + 2, py, mx + mw - 2, py }
        local used = FB.put(mx + 2, py, pwText, colors.white, colors.black, clip, mw - 4)
        local cx = mx + 2 + used
        if cx <= mx + mw - 2 then FB.put(cx, py, " ", colors.black, colors.white) end
        if m.err then
            FB.put(mx + 2, my + 3, UI.trunc(m.err, mw - 4), colors.red, colors.black)
        end
        local b1, b2
        if mw >= 16 then b1, b2 = "[登录]", "[取消]" else b1, b2 = "登录", "取消" end
        local w1, w2 = UI.clen(b1), UI.clen(b2)
        local total = w1 + (m.canCancel and (1 + w2) or 0)
        local bx2 = mx + math.max(1, math.floor((mw - total) / 2))
        local ry = my + mh - 2
        if ry < my + 1 then ry = my + 1 end
        FB.put(bx2, ry, b1, colors.black, colors.lime)
        hits[#hits + 1] = { x = bx2, y = ry, w = w1, h = 1, a = "mok" }
        if m.canCancel then
            FB.put(bx2 + w1 + 1, ry, b2, colors.white, colors.red)
            hits[#hits + 1] = { x = bx2 + w1 + 1, y = ry, w = w2, h = 1, a = "mno" }
        end
        W.modalHits = hits
        return
    end

    if m.kind == "prompt" then
        FB.rect(mx + 1, by, mw - 2, 1, colors.white, colors.black)
        local clip = { mx + 2, by, mx + mw - 2, by }
        local shown = m.secret and string.rep("*", UI.nchars(m.text or "")) or m.text
        local used = FB.put(mx + 2, by, "> " .. shown, colors.white, colors.black, clip, mw - 4)
        local cx = mx + 2 + used
        if cx <= mx + mw - 2 then
            FB.put(cx, by, " ", colors.black, colors.white)
        end
    else
        FB.put(mx + 2, by, UI.trunc(m.text or "", mw - 4), colors.white, colors.black)
    end
    local b1, b2
    if mw >= 16 then b1, b2 = "[确定]", "[取消]" else b1, b2 = "确定", "取消" end
    local w1, w2 = UI.clen(b1), UI.clen(b2)
    local total = w1 + 1 + w2
    local bx = mx + math.max(1, math.floor((mw - total) / 2))
    local ry = my + mh - 2
    if ry < my + 1 then ry = my + 1 end
    FB.put(bx, ry, b1, colors.black, colors.lime)
    FB.put(bx + w1 + 1, ry, b2, colors.white, colors.red)
    W.modalHits = {
        { x = bx, y = ry, w = w1, h = 1, a = "mok" },
        { x = bx + w1 + 1, y = ry, w = w2, h = 1, a = "mno" },
    }
end

function M.render()
    if not FB then return end
    FB.clear(colors.blue)
    drawDesktop()
    for _, win in ipairs(W.windows) do
        if not win.hidden then drawWindow(win) end
    end
    drawTaskbar()
    if W.startOpen then drawStartMenu() end
    if W.modal then drawModal() end
    FB.flush(S.scr)
end

-- ====================== 触屏 / 鼠标点击 ======================
local function touchModal(x, y)
    local a = hitTest(W.modalHits, x, y)
    local m = W.modal
    if not m then return end
    if m.kind == "login" then
        if a == "mok" then
            loginAttempt(m)
        elseif a == "mno" then
            if m.canCancel then modalClose(nil) end
        elseif a and a:sub(1, 11) == "login_user:" then
            local u = a:sub(12)
            if u == "root" or u == "user" then
                m.user = u
                m.text = ""
                m.err = nil
            end
        end
        return true
    end
    if a == "mok" then
        if m.kind == "prompt" then modalClose(m.text) else modalClose(true) end
    elseif a == "mno" then
        modalClose(false)
    end
    return true
end

local function deliverClick(win, gx, gy)
    if win.err then return end
    local a = hitTest(win.hits, gx, gy)
    if a then
        local inst = win.inst
        if inst and inst.action then
            local ok, err = pcall(inst.action, a, gx, gy)
            if not ok then win.err = tostring(err) end
        end
        return
    end
    if win.inst and win.inst.touch then
        local ok, err = pcall(win.inst.touch, gx, gy)
        if not ok then win.err = tostring(err) end
    end
end

function M.touch(x, y)
    x, y = math.floor(x), math.floor(y)
    if x < 1 or y < 1 or x > S.w or y > S.h then return end
    if W.modal then touchModal(x, y); return end
    if W.startOpen then
        local a = hitTest(W.menuHits, x, y)
        W.startOpen = false
        if a and a:sub(1, 4) == "app:" then
            local idx = tonumber(a:sub(5))
            local app = (REG.list or {})[idx or 0]
            if app then M.openApp(app.id) end
        elseif a == "shutdown" or a == "reboot" then
            powerAction(a)
        end
        return
    end
    if W.drag then
        local d = W.drag
        if d.win then moveWindow(d.win, x - d.offX, y - d.offY) end
        W.drag = nil
        return
    end
    -- 任务栏
    if y == S.h then
        local a = hitTest(W.barHits, x, y)
        if a == "start" then
            W.startOpen = true
            W.startSel = 1
        elseif a and a:sub(1, 4) == "win:" then
            local win = findWin(tonumber(a:sub(5)) or -1)
            if win then
                if win == W.focus and not win.hidden then
                    minimizeWin(win)
                else
                    focusWin(win)
                end
            end
        end
        return
    end
    -- 窗口 (从最上层往下)
    for i = #W.windows, 1, -1 do
        local win = W.windows[i]
        if not win.hidden and x >= win.x and x < win.x + win.w and y >= win.y and y < win.y + win.h then
            focusWin(win)
            if y == win.y then
                local minX = win.x + win.w - 9
                local maxX = win.x + win.w - 6
                local closeX = win.x + win.w - 3
                if x >= closeX and x <= closeX + 2 then
                    M.close(win)
                elseif x >= maxX and x <= maxX + 2 then
                    maximizeWin(win)
                elseif x >= minX and x <= minX + 2 then
                    minimizeWin(win)
                elseif not win.max then
                    W.drag = { win = win, offX = x - win.x, offY = y - win.y }
                end
                return
            end
            local gx = x - (win.x + 1) + 1
            local gy = y - (win.y + 1) + 1
            if gx >= 1 and gy >= 1 and gx <= win.w - 2 and gy <= win.h - 2 then
                deliverClick(win, gx, gy)
            end
            return
        end
    end
    -- 桌面图标
    local a = hitTest(W.desHits, x, y)
    if a and a:sub(1, 4) == "app:" then
        local id = a:sub(5)
        if id and id ~= "" then M.openApp(id) end
    end
end

-- 终端鼠标拖动: 实时移动窗口
function M.dragTo(x, y)
    local d = W.drag
    if not d or not d.win then return end
    x, y = math.floor(x), math.floor(y)
    moveWindow(d.win, x - d.offX, y - d.offY)
end

-- 终端鼠标松开: 结束拖动 (显示器触摸没有松开事件, 靠下一次点击放下)
function M.release()
    if W.drag then W.drag = nil end
end

-- ====================== 键盘 ======================
function M.key(k)
    -- 追踪 Ctrl 是否按住 (CC 不直接告诉应用 Ctrl 组合键)
    local isCtrlKey = (k == keys.leftCtrl or k == keys.rightCtrl)
    if isCtrlKey then W.ctrl = true end
    local ctrlDown = (W.ctrl and true) or false
    if not isCtrlKey then W.ctrl = false end -- 一次组合键只用一次, 防止 Ctrl 状态卡住
    if W.modal then
        local m = W.modal
        if m.kind == "login" then
            if k == keys.enter or k == keys.numPadEnter then
                loginAttempt(m)
            elseif k == keys.backspace then
                local s = m.text or ""
                local n = #s
                if n > 0 then
                    local i = n
                    while i > 1 and s:byte(i) >= 0x80 and s:byte(i) < 0xC0 do i = i - 1 end
                    m.text = s:sub(1, i - 1)
                end
            elseif k == keys.left or k == keys.right or k == keys.tab then
                m.user = (m.user == "root") and "user" or "root"
                m.text = ""
                m.err = nil
            elseif k == KEY_ESC then
                if m.canCancel then modalClose(nil) end
            end
            return
        end
        if m.kind == "prompt" then
            if k == keys.enter or k == keys.numPadEnter then
                modalClose(m.text)
            elseif k == KEY_ESC then
                modalClose(false)
            elseif k == keys.backspace then
                local s = m.text
                local n = #s
                if n > 0 then
                    local i = n
                    while i > 1 and s:byte(i) >= 0x80 and s:byte(i) < 0xC0 do i = i - 1 end
                    m.text = s:sub(1, i - 1)
                end
            end
        else
            if k == keys.enter or k == keys.numPadEnter then
                modalClose(true)
            elseif k == KEY_ESC or k == keys.backspace then
                modalClose(false)
            end
        end
        return
    end
    if W.startOpen then
        local list = REG.list or {}
        local total = #list + #MENU_SPECIAL
        if k == KEY_ESC or k == keys.f3 then
            W.startOpen = false
        elseif k == keys.up then
            W.startSel = math.max(1, W.startSel - 1)
        elseif k == keys.down then
            W.startSel = math.min(math.max(1, total), W.startSel + 1)
        elseif k == keys.enter or k == keys.numPadEnter then
            local sel = W.startSel
            W.startOpen = false
            if sel <= #list then
                local app = list[sel]
                if app then M.openApp(app.id) end
            else
                local sp = MENU_SPECIAL[sel - #list]
                if sp then powerAction(sp.act) end
            end
        end
        return
    end
    if W.drag then return end
    if k == keys.f3 then
        W.startOpen = true
        W.startSel = 1
        return
    end
    if k == keys.tab then
        local n = #W.windows
        if n > 0 then
            local idx = 0
            for i, w in ipairs(W.windows) do
                if w == W.focus then idx = i end
            end
            focusWin(W.windows[idx % n + 1])
        end
        return
    end
    if k == keys.f4 then
        if W.focus then M.close(W.focus) end
        return
    end
    if k == keys.f6 then
        if W.focus then minimizeWin(W.focus) end
        return
    end
    if k == keys.f7 then
        if W.focus then maximizeWin(W.focus) end
        return
    end
    if k == keys.f5 then
        if M.reloadApps then M.reloadApps() end
        return
    end
    if W.focus and W.focus.inst and W.focus.inst.key and not W.focus.err then
        local ok, err = pcall(W.focus.inst.key, k, ctrlDown)
        if not ok then W.focus.err = tostring(err) end
    end
end

-- 松开 Ctrl 时清掉 Ctrl 状态
function M.keyUp(k)
    if k == keys.leftCtrl or k == keys.rightCtrl then
        W.ctrl = false
    end
end

-- 粘贴 (Ctrl+V / Cmd+V 会触发 paste 事件): 对话框写入文字, 或交给当前窗口的 paste(text)
function M.paste(text)
    if type(text) ~= "string" then return end
    local clean = text:gsub("[\r\n\t]", " "):gsub("[%z\1-\31\127]", "")
    if clean == "" then return end
    if W.modal then
        local m = W.modal
        if m.kind == "prompt" then
            local chars = UI.chars(clean)
            while #chars > 0 and UI.clen(m.text) + UI.clen(table.concat(chars)) > 40 do
                table.remove(chars)
            end
            if #chars > 0 then m.text = m.text .. table.concat(chars) end
        elseif m.kind == "login" then
            local chars = UI.chars(clean)
            while #chars > 0 and UI.nchars(m.text or "") + #chars > 32 do
                table.remove(chars)
            end
            if #chars > 0 then m.text = (m.text or "") .. table.concat(chars) end
        end
        return
    end
    local win = W.focus
    if win and win.inst and win.inst.paste and not win.err then
        local ok, err = pcall(win.inst.paste, clean)
        if not ok then win.err = tostring(err) end
    end
end

function M.char(c)
    if W.modal then
        local m = W.modal
        if m.kind == "login" then
            if c and #c > 0 then
                local b = c:byte(1)
                if b >= 0x20 and b ~= 0x7F then
                    if UI.nchars(m.text or "") < 32 then
                        m.text = (m.text or "") .. c
                        m.err = nil
                    end
                end
            end
            return
        end
        if m.kind == "prompt" and c and #c > 0 then
            local b = c:byte(1)
            if b >= 0x20 and b ~= 0x7F then
                if UI.clen(m.text) + UI.clen(c) <= 40 then
                    m.text = m.text .. c
                end
            end
        end
        return
    end
    if not c or #c == 0 then return end
    local b = c:byte(1)
    if b < 0x20 or b == 0x7F then return end
    if W.focus and W.focus.inst and W.focus.inst.char and not W.focus.err then
        local ok, err = pcall(W.focus.inst.char, c)
        if not ok then W.focus.err = tostring(err) end
    end
end

-- 每秒 tick: 状态栏倒计时 + 让各个应用做后台事 (比如音乐喂扬声器)
function M.tick()
    if W.status then
        W.status.ttl = (W.status.ttl or 3) - 1
        if W.status.ttl <= 0 then W.status = nil end
    end
    for _, win in ipairs(W.windows) do
        if win.inst and win.inst.tick and not win.err then
            local ok, err = pcall(win.inst.tick)
            if not ok then win.err = tostring(err) end
        end
    end
end

-- 把某些系统事件转给所有应用 (speaker_audio_empty / peripheral ...)
function M.event(e, p1, p2, p3)
    for _, win in ipairs(W.windows) do
        if win.inst and win.inst.event and not win.err then
            local ok, err = pcall(win.inst.event, e, p1, p2, p3)
            if not ok then win.err = tostring(err) end
        end
    end
end

return M
