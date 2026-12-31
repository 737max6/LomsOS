-- /os/main.lua   LomsOS · 启动与主循环
local VERSION = "1.2.1"
local UI = dofile("/os/ui.lua")
local AUTH = dofile("/os/auth.lua")
local WM = dofile("/os/wm.lua")
local REG = dofile("/os/apps.lua")

local function readConfig()
    local cfg = { lang = "zh", monitor = "auto", scale = "auto" }
    if fs.exists("/os/config.txt") then
        pcall(function()
            local h = fs.open("/os/config.txt", "r")
            if not h then return end
            local txt = h.readAll() or ""
            h.close()
            for line in txt:gmatch("[^\r\n]+") do
                line = line:gsub("#.*$", "")
                local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
                if k and v and v ~= "" then cfg[k] = v end
            end
        end)
    end
    return cfg
end

local function hasType(name, want)
    local ok, t = pcall(peripheral.getType, name)
    if not ok then return false end
    if type(t) == "table" then
        for _, v in ipairs(t) do
            if v == want then return true end
        end
        return false
    end
    return t == want
end

-- 找显示屏: 优先直接贴在电脑旁边的 (名字不是 monitor_N); 没有就取第一块
local function findMonitor(cfg)
    if cfg.monitor and cfg.monitor ~= "auto" then
        if hasType(cfg.monitor, "monitor") then return cfg.monitor end
    end
    local list = {}
    local ok, names = pcall(peripheral.getNames)
    if not ok or type(names) ~= "table" then return nil end
    for _, n in ipairs(names) do
        if hasType(n, "monitor") then list[#list + 1] = n end
    end
    table.sort(list)
    for _, n in ipairs(list) do
        if not n:match("^monitor_") then return n end
    end
    return list[1]
end

local function setupScreen(cfg)
    local name = findMonitor(cfg)
    if name then
        local ok, mon = pcall(peripheral.wrap, name)
        if ok and mon then
            local scale
            if cfg.scale == "auto" then
                local ok1 = pcall(mon.setTextScale, 1)
                local w1, h1 = mon.getSize()
                if ok1 and w1 and h1 and w1 >= 45 and h1 >= 18 then
                    scale = 1
                else
                    scale = 0.5
                end
            else
                scale = tonumber(cfg.scale) or 0.5
            end
            pcall(mon.setTextScale, scale)
            local w, h = mon.getSize()
            local okc, isCol = pcall(mon.isColor)
            return {
                name = name, scr = mon, w = w, h = h,
                touch = okc and isCol and true or false,
                monitor = true,
            }
        end
    end
    local w, h = term.getSize()
    return { name = nil, scr = term, w = w, h = h, touch = false, monitor = false }
end

-- 启动画面 (画在当前使用的显示设备上: 显示屏或本机终端)
local function showSplash(S)
    local scr = S.scr
    local w, h = S.w, S.h
    local function putLine(y, text, fg)
        if y < 1 or y > h then return end
        local n = UI.clen(text)
        local x = math.max(1, math.floor((w - n) / 2) + 1)
        scr.setBackgroundColor(colors.black)
        scr.setTextColor(fg)
        scr.setCursorPos(x, y)
        scr.write(UI.wide(text))
    end
    pcall(function()
        scr.setBackgroundColor(colors.black)
        scr.clear()
    end)
    local mid = math.floor(h / 2)
    if h >= 10 then
        putLine(math.max(1, mid - 2), "LomsOS", colors.cyan)
        putLine(math.max(1, mid - 1), "v" .. VERSION, colors.lightGray)
    else
        putLine(math.max(1, mid - 1), "LomsOS", colors.cyan)
        putLine(math.max(1, mid), "v" .. VERSION, colors.lightGray)
    end
    local bw = math.max(4, math.min(w - 2, 28))
    local bx = math.max(1, math.floor((w - bw) / 2) + 1)
    local by = math.min(h, mid + 1)
    local steps = 6
    for i = 0, steps do
        local fill = math.floor(bw * i / steps)
        local bar = string.rep("#", fill) .. string.rep("-", bw - fill)
        scr.setBackgroundColor(colors.black)
        scr.setTextColor(colors.green)
        scr.setCursorPos(bx, by)
        scr.write(bar)
        if by + 1 <= h then
            scr.setTextColor(colors.lightGray)
            scr.setCursorPos(bx, by + 1)
            scr.write(UI.wide(i < steps and "正在启动 LomsOS..." or "加载完成"))
        end
        if i < steps then os.sleep(0.25) end
    end
end

local function main()
    local cfg = readConfig()
    local S = setupScreen(cfg)

    -- 启动画面
    pcall(function() showSplash(S) end)

    -- 电脑自己的屏幕上打启动信息 (只有用显示屏时, 本机终端才留给日志)
    if S.monitor then
        pcall(function()
            term.setBackgroundColor(colors.black)
            term.setTextColor(colors.white)
            term.clear()
            term.setCursorPos(1, 1)
            term.write(UI.wide("LomsOS v" .. VERSION) .. "\n")
            term.setTextColor(colors.lightGray)
            local desc
            if S.monitor then
                desc = "屏幕: " .. tostring(S.name) .. "  " .. S.w .. "x" .. S.h
                    .. (S.touch and "  触摸" or "  普通屏(不能触摸)")
            else
                desc = "屏幕: 本机终端  " .. S.w .. "x" .. S.h
            end
            term.write(UI.wide(desc) .. "\n")
            term.write(UI.wide("Ctrl+T 退回 CraftOS 命令行") .. "\n")
        end)
    end

    local registry = REG
    registry.loadAll()

    WM.init(S, registry, cfg)
    WM.reloadApps = function()
        registry.loadAll()
        WM.notify("已重新扫描应用")
    end

    -- 用户目录
    pcall(function()
        if not fs.exists("/home") then fs.makeDir("/home") end
        if not fs.exists("/home/user") then fs.makeDir("/home/user") end
    end)

    local function openStart()
        if registry.find("files") then WM.openApp("files") end
    end
    if AUTH.needsLogin() then
        AUTH.setUser("user")
        WM.login(false, function(u)
            if u then
                WM.notify("已登录: " .. u)
                openStart()
            end
        end)
    else
        AUTH.setUser("user")
        openStart()
        WM.notify("当前用户: user (用 sudo 切 root)")
    end
    WM.render()

    local timer = os.startTimer(1)
    while true do
        local e, p1, p2, p3 = os.pullEvent()
        local redraw = false
        if e == "timer" and p1 == timer then
            WM.tick()
            timer = os.startTimer(1)
            redraw = true
        elseif e == "monitor_touch" then
            if S.monitor and p1 == S.name then
                WM.touch(p2, p3)
                redraw = true
            end
        elseif e == "mouse_click" and not S.monitor then
            if p1 == 1 then
                WM.touch(p2, p3)
                redraw = true
            end
        elseif e == "mouse_drag" and not S.monitor then
            if p1 == 1 then WM.dragTo(p2, p3); redraw = true end
        elseif e == "mouse_up" and not S.monitor then
            WM.release()
            redraw = true
        elseif e == "key" then
            WM.key(p1)
            redraw = true
        elseif e == "char" then
            WM.char(p1)
            redraw = true
        elseif e == "paste" then
            WM.paste(p1)
            redraw = true
        elseif e == "key_up" then
            WM.keyUp(p1)
        elseif e == "speaker_audio_empty" or e == "peripheral" or e == "peripheral_detach" then
            WM.event(e, p1, p2, p3)
            if e ~= "speaker_audio_empty" then redraw = true end
        elseif e == "monitor_resize" or e == "term_resize" then
            local w, h = S.scr.getSize()
            if w and h then
                S.w, S.h = w, h
                WM.resize(w, h)
                redraw = true
            end
        end
        if redraw then WM.render() end
    end
end

main()
