-- /os/ui.lua  LomsOS · 文本排版 / 帧缓冲 / 绘制工具
-- 说明: cc_utf8_compat 把汉字画在 1 格里但字形约 2 格宽, 所以本模块统一按
-- "宽字符占 2 格" 排: 绘制时写字符 + 右侧补一个空格格, 各种宽度计算也按 2 格算。
local colorsG = colors

local M = {}

local WIDE = {
    { 0x1100, 0x115F }, { 0x2E80, 0x303E }, { 0x3041, 0x33FF },
    { 0x3400, 0x4DBF }, { 0x4E00, 0x9FFF }, { 0xA000, 0xA4CF },
    { 0xAC00, 0xD7A3 }, { 0xF900, 0xFAFF }, { 0xFE30, 0xFE4F },
    { 0xFF00, 0xFF60 }, { 0xFFE0, 0xFFE6 },
}

local function isWide(cp)
    if cp >= 0x20000 then return true end
    for i = 1, #WIDE do
        local r = WIDE[i]
        if cp >= r[1] and cp <= r[2] then return true end
    end
    return false
end
M.isWide = isWide

-- 取 i 处的 UTF-8 字符: codepoint, 字节数
local function decodeAt(s, i)
    local b = s:byte(i)
    if not b then return nil, 1 end
    if b < 0x80 then return b, 1 end
    if b < 0xE0 then
        local b2 = s:byte(i + 1) or 0
        return (b - 0xC0) * 0x40 + (b2 - 0x80), 2
    elseif b < 0xF0 then
        local b2, b3 = s:byte(i + 1) or 0, s:byte(i + 2) or 0
        return (b - 0xE0) * 0x1000 + (b2 - 0x80) * 0x40 + (b3 - 0x80), 3
    end
    local b2, b3, b4 = s:byte(i + 1) or 0, s:byte(i + 2) or 0, s:byte(i + 3) or 0
    return (b - 0xF0) * 0x40000 + (b2 - 0x80) * 0x1000 + (b3 - 0x80) * 0x40 + (b4 - 0x80), 4
end
M.decodeAt = decodeAt

-- 占几格
function M.clen(s)
    s = tostring(s)
    local c, i = 0, 1
    while i <= #s do
        local cp, n = decodeAt(s, i)
        if not cp then break end
        c = c + (isWide(cp) and 2 or 1)
        i = i + n
    end
    return c
end

-- 截到 maxW 格以内 (返回纯文本, 不补空格)
function M.trunc(s, maxW)
    s = tostring(s)
    if maxW <= 0 then return "" end
    local out, c, i = {}, 0, 1
    while i <= #s do
        local cp, n = decodeAt(s, i)
        if not cp then break end
        local w = isWide(cp) and 2 or 1
        if c + w > maxW then break end
        out[#out + 1] = s:sub(i, i + n - 1)
        c = c + w
        i = i + n
    end
    return table.concat(out)
end

-- 给 term.write 直接打印用: 宽字符后补空格, 显示宽度 == clen
function M.fit(s, maxW)
    s = tostring(s)
    if maxW <= 0 then return "" end
    local out, c, i = {}, 0, 1
    while i <= #s do
        local cp, n = decodeAt(s, i)
        if not cp then break end
        local w = isWide(cp) and 2 or 1
        if c + w > maxW then break end
        local ch = s:sub(i, i + n - 1)
        if w == 2 then out[#out + 1] = ch .. " " else out[#out + 1] = ch end
        c = c + w
        i = i + n
    end
    return table.concat(out)
end

function M.wide(s)
    return M.fit(tostring(s), 4096)
end

function M.center(s, w)
    s = tostring(s)
    local n = M.clen(s)
    if n >= w then return M.fit(s, w) end
    local left = math.floor((w - n) / 2)
    local right = w - n - left
    return string.rep(" ", left) .. M.fit(s, n) .. string.rep(" ", right)
end

-- 字符(码点)数量
function M.nchars(s)
    s = tostring(s)
    local n, i = 0, 1
    while i <= #s do
        local cp, len = decodeAt(s, i)
        if not cp then break end
        i = i + len
        n = n + 1
    end
    return n
end

-- UTF-8 字符列表
function M.chars(s)
    s = tostring(s)
    local out, i = {}, 1
    while i <= #s do
        local cp, len = decodeAt(s, i)
        if not cp then break end
        out[#out + 1] = s:sub(i, i + len - 1)
        i = i + len
    end
    return out
end

-- CC 颜色编号 -> term.blit 用的字符 (0=白 1=橙 ... f=黑)
local BLIT = {
    [colorsG.white] = "0", [colorsG.orange] = "1", [colorsG.magenta] = "2",
    [colorsG.lightBlue] = "3", [colorsG.yellow] = "4", [colorsG.lime] = "5",
    [colorsG.pink] = "6", [colorsG.gray] = "7", [colorsG.lightGray] = "8",
    [colorsG.cyan] = "9", [colorsG.purple] = "a", [colorsG.blue] = "b",
    [colorsG.brown] = "c", [colorsG.green] = "d", [colorsG.red] = "e",
    [colorsG.black] = "f",
}

-- ====================== 帧缓冲 ======================
function M.newFramebuffer(w, h)
    local fb = { w = w, h = h, txt = {}, fg = {}, bg = {} }
    for y = 1, h do
        fb.txt[y], fb.fg[y], fb.bg[y] = {}, {}, {}
        for x = 1, w do
            fb.txt[y][x] = " "
            fb.fg[y][x] = colorsG.white
            fb.bg[y][x] = colorsG.black
        end
    end

    function fb.clear(bg)
        bg = bg or colorsG.black
        for y = 1, h do
            local t, f, b = fb.txt[y], fb.fg[y], fb.bg[y]
            for x = 1, w do
                t[x], f[x], b[x] = " ", colorsG.white, bg
            end
        end
    end

    -- 矩形填充(空格); 只有已存在的格子才改
    function fb.rect(x, y, rw, rh, fg, bg, clip)
        fg = fg or colorsG.white
        bg = bg or colorsG.black
        local x1, y1, x2, y2 = x, y, x + rw - 1, y + rh - 1
        if clip then
            x1 = math.max(x1, clip[1]); y1 = math.max(y1, clip[2])
            x2 = math.min(x2, clip[3]); y2 = math.min(y2, clip[4])
        end
        x1 = math.max(1, x1); y1 = math.max(1, y1)
        x2 = math.min(w, x2); y2 = math.min(h, y2)
        for yy = y1, y2 do
            local t, f, b = fb.txt[yy], fb.fg[yy], fb.bg[yy]
            for xx = x1, x2 do
                t[xx], f[xx], b[xx] = " ", fg, bg
            end
        end
    end

    -- 写一段原始文本 (自动处理宽字符占 2 格), 返回实际占了几格
    function fb.put(x, y, s, fg, bg, clip, maxCells)
        if type(s) ~= "string" then s = tostring(s) end
        if y < 1 or y > h then return 0 end
        fg = fg or colorsG.white
        bg = bg or colorsG.black
        local cx1, cy1, cx2, cy2 = 1, 1, w, h
        if clip then
            cx1, cy1, cx2, cy2 = clip[1], clip[2], clip[3], clip[4]
        end
        if y < cy1 or y > cy2 then return 0 end
        local t, f, b = fb.txt[y], fb.fg[y], fb.bg[y]
        local cells, i = 0, 1
        while i <= #s do
            local cp, len = decodeAt(s, i)
            if not cp then break end
            local cw = isWide(cp) and 2 or 1
            if maxCells and cells + cw > maxCells then break end
            if x + cells + cw - 1 > cx2 then break end
            local ch = s:sub(i, i + len - 1)
            local xx = x + cells
            for k = 0, cw - 1 do
                local px = xx + k
                if px >= cx1 and px <= cx2 then
                    t[px] = (k == 0) and ch or " "
                    f[px], b[px] = fg, bg
                end
            end
            cells = cells + cw
            i = i + len
        end
        return cells
    end

    -- 整帧刷到屏幕
    function fb.flush(scr)
        pcall(scr.setCursorBlink, false)
        for y = 1, h do
            local t, f, b = {}, {}, {}
            local rowT, rowF, rowB = fb.txt[y], fb.fg[y], fb.bg[y]
            for x = 1, w do
                t[x] = rowT[x]
                f[x] = BLIT[rowF[x]] or "0"
                b[x] = BLIT[rowB[x]] or "f"
            end
            scr.setCursorPos(1, y)
            scr.blit(table.concat(t), table.concat(f), table.concat(b))
        end
    end

    return fb
end

-- ====================== 窗口内容画布 ======================
function M.newGfx(fb, x0, y0, w, h)
    local g = { w = w, h = h, hits = {} }
    local clip = { x0, y0, x0 + w - 1, y0 + h - 1 }

    function g.clear(bg)
        fb.rect(x0, y0, w, h, colorsG.white, bg or colorsG.black, clip)
    end

    function g.put(x, y, s, fg, bg)
        return fb.put(x0 + x - 1, y0 + y - 1, s, fg, bg, clip)
    end

    -- 画满 ww 格: 文本(截断) + 右侧补背景空格
    function g.pad(x, y, ww, s, fg, bg)
        fg = fg or colorsG.white
        bg = bg or colorsG.black
        local used = fb.put(x0 + x - 1, y0 + y - 1, s, fg, bg, clip, ww)
        if used < ww then
            fb.rect(x0 + x - 1 + used, y0 + y - 1, ww - used, 1, fg, bg, clip)
        end
        return used
    end

    function g.fill(x, y, ww, hh, fg, bg)
        fb.rect(x0 + x - 1, y0 + y - 1, ww, hh, fg, bg, clip)
    end

    function g.center(y, s, fg, bg)
        local n = M.clen(s)
        local left = math.max(0, math.floor((w - n) / 2))
        g.pad(left + 1, y, w - left, s, fg, bg)
    end

    function g.hit(x, y, ww, hh, action)
        g.hits[#g.hits + 1] = { x = x, y = y, w = ww, h = hh, a = action }
    end

    -- 按钮: 画 [label] 并登记点击区域, 返回宽度(格)
    function g.button(x, y, label, bg, fg, action, opts)
        opts = opts or {}
        local text = opts.plain and label or ("[" .. label .. "]")
        local ww = M.clen(text)
        g.pad(x, y, ww, text, fg or colorsG.black, bg or colorsG.lime)
        if action then g.hit(x, y, ww, 1, action) end
        return ww
    end

    return g
end

return M
