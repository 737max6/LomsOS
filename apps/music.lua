-- /apps/music.lua  音乐播放器
-- 播放目录里的 .dfpwm 文件 (mp3/ogg/flac... 要先转成 .dfpwm 才能播)
-- 键盘: ↑↓ 选歌 回车 播放/停止 空格 停止  ←→ 上首/下首  = - 音量  r 重新扫描
-- 触摸: 点歌 = 播放/停止; 底部按钮
-- 窗口最小化 / 不在前台时也会继续播放 (WM 会把 tick 和扬声器事件转发过来)
local UI = dofile("/os/ui.lua")

local M = {}
M.id = "music"
M.name = "音乐"
M.icon = "♪"
M.width = 50
M.height = 18

local AUDIO_EXT = {
    dfpwm = true,
    ogg = true, mp3 = true, flac = true, wav = true,
    m4a = true, aac = true, opus = true, wma = true,
}

local okReq, dfpwm = pcall(require, "cc.audio.dfpwm")
if not okReq then dfpwm = nil end

local function fmtSize(n)
    n = tonumber(n) or 0
    if n < 1024 then return n .. "B" end
    if n < 1024 * 1024 then return string.format("%.1fK", n / 1024) end
    return string.format("%.1fM", n / 1024 / 1024)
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

local function allNames()
    local out, seen = {}, {}
    local function add(n)
        if type(n) == "string" and not seen[n] then
            seen[n] = true
            out[#out + 1] = n
        end
    end
    local ok, locals = pcall(peripheral.getNames)
    if not ok or type(locals) ~= "table" then locals = {} end
    for _, n in ipairs(locals) do add(n) end
    for _, n in ipairs(locals) do
        if hasType(n, "modem") then
            local okm, m = pcall(peripheral.wrap, n)
            if okm and m and type(m.getNamesRemote) == "function" then
                local okr, remote = pcall(m.getNamesRemote)
                if okr and type(remote) == "table" then
                    for _, r in ipairs(remote) do add(r) end
                end
            end
        end
    end
    return out
end

local function findSpeakers()
    local out = {}
    local names = allNames()
    table.sort(names)
    for _, name in ipairs(names) do
        if hasType(name, "speaker") then out[#out + 1] = name end
    end
    return out
end

function M.new(ctx, params)
    local dir = "/music"
    if not fs.exists(dir) and fs.exists("/home/user/music") then dir = "/home/user/music" end
    if type(params) == "string" and params ~= "" then
        if params:sub(1, 1) ~= "/" then params = "/" .. params end
        dir = params
    end

    local songs = {}
    local sel, offset = 1, 0
    local speakers = findSpeakers()
    local handle, decoder, cur, playing, ended, pending = nil, nil, nil, false, false, nil
    local volume = 1.5
    local readBytes = 0
    local msg, msgUntil = nil, 0
    local lay = { top = 3, rows = 10, rowW = 0, w = 0, h = 0, sb = false }
    local CHUNK = 16 * 1024

    local function say(t, secs)
        msg = tostring(t)
        msgUntil = os.clock() + (secs or 3)
    end

    local function currentSong()
        return cur and songs[cur] or nil
    end

    local function updateTitle()
        local s = currentSong()
        if playing and s then
            ctx.setTitle("♪ " .. tostring(s.label or s.name))
        else
            ctx.setTitle("音乐")
        end
    end

    local function loadNames()
        local map = {}
        pcall(function()
            local path = (dir == "/") and "/names.txt" or (dir .. "/names.txt")
            if not fs.exists(path) then return end
            local h = fs.open(path, "r")
            if not h then return end
            local txt = h.readAll() or ""
            h.close()
            for line in txt:gmatch("[^\r\n]+") do
                if not line:match("^%s*#") then
                    local k, v = line:match("^([^=]+)=(.+)$")
                    if k and v then
                        k = k:gsub("^%s+", ""):gsub("%s+$", "")
                        map[k] = v
                    end
                end
            end
        end)
        return map
    end

    local function stopSong()
        for _, s in ipairs(speakers) do
            pcall(function() peripheral.call(s, "stop") end)
        end
        if handle then pcall(function() handle.close() end) end
        handle, decoder, pending = nil, nil, nil
        playing, ended, cur = false, false, nil
        readBytes = 0
        updateTitle()
    end

    local function sendPending()
        if not pending then return end
        for _, s in ipairs(speakers) do
            if not pending.done[s] then
                local ok, acc = pcall(function()
                    return peripheral.call(s, "playAudio", pending.pcm, volume)
                end)
                if ok and acc ~= false then pending.done[s] = true end
            end
        end
        local all = true
        for _, s in ipairs(speakers) do
            if not pending.done[s] then all = false; break end
        end
        if all then pending = nil end
    end

    local function feedSpeaker()
        -- 一次最多喂 4 块, 防止一口气读完整个文件
        local guard = 0
        while playing and not ended and not pending and guard < 4 do
            guard = guard + 1
            if not handle then ended = true; break end
            local chunk = handle.read(CHUNK)
            if not chunk then
                ended = true
                break
            end
            local okPcm, pcm = pcall(decoder, chunk)
            if not okPcm then
                say("解码失败")
                stopSong()
                return
            end
            readBytes = readBytes + #chunk
            pending = { pcm = pcm, done = {} }
            sendPending()
        end
    end

    local function scan()
        local prevFile = currentSong() and currentSong().file
        local prevSel = songs[sel] and songs[sel].file
        local nameMap = loadNames()
        local list = {}
        pcall(function()
            if not fs.exists(dir) then return end
            local names = fs.list(dir)
            if type(names) ~= "table" then return end
            for _, n in ipairs(names) do
                local ext = string.lower(string.match(n, "%.([%w]+)$") or "")
                if AUDIO_EXT[ext] then
                    local path = (dir == "/") and ("/" .. n) or (dir .. "/" .. n)
                    local size = 0
                    pcall(function() size = fs.getSize(path) or 0 end)
                    local base = string.match(n, "^(.*)%.[%w]+$") or n
                    local label = nameMap[base] or base
                    list[#list + 1] = { file = path, name = n, label = label, size = size, ok = (ext == "dfpwm") }
                end
            end
        end)
        table.sort(list, function(a, b)
            local ka, kb = string.lower(tostring(a.label)), string.lower(tostring(b.label))
            if ka == kb then return a.name < b.name end
            return ka < kb
        end)
        songs = list
        local function findIdx(file)
            if not file then return nil end
            for i, s in ipairs(list) do
                if s.file == file then return i end
            end
            return nil
        end
        cur = cur and findIdx(prevFile) or nil
        sel = findIdx(prevSel) or 1
        if sel > #songs then sel = #songs end
        if sel < 1 then sel = 1 end
        if playing and not cur then stopSong() end
    end

    local function nextPlayable(afterIdx)
        local n = #songs
        if n == 0 then return nil end
        for i = 1, n do
            local idx = (afterIdx + i - 1) % n + 1
            if songs[idx].ok then return idx end
        end
        return nil
    end

    local function prevPlayable(beforeIdx)
        local n = #songs
        if n == 0 then return nil end
        for i = 1, n do
            local idx = (beforeIdx - i + n - 1) % n + 1
            if songs[idx].ok then return idx end
        end
        return nil
    end

    local function openSong(idx)
        local song = songs[idx]
        if not song or not song.ok then return false end
        if not dfpwm then say("缺少 cc.audio.dfpwm (需要新版 CC: Tweaked)"); return false end
        if #speakers == 0 then say("没有扬声器"); return false end
        stopSong()
        local okH, h = pcall(fs.open, song.file, "rb")
        if not okH or not h then
            say("打不开: " .. tostring(song.label or song.name))
            return false
        end
        handle, decoder = h, dfpwm.make_decoder()
        cur, playing, ended, pending, readBytes = idx, true, false, nil, 0
        updateTitle()
        feedSpeaker()
        return true
    end

    local function onSongEnd()
        if not playing then return end
        local idx = nextPlayable(cur or 0)
        if idx then openSong(idx) else stopSong() end
    end

    local function pump()
        if not playing then return end
        sendPending()
        if not pending then
            if ended then
                onSongEnd()
            else
                feedSpeaker()
            end
        end
    end

    local function setVolume(d)
        volume = volume + d
        if volume > 3 then volume = 3 end
        if volume < 0 then volume = 0 end
    end

    local function ensureVisible()
        local n = #songs
        if n == 0 then return end
        if sel < 1 then sel = 1 end
        if sel > n then sel = n end
        local rows = math.max(1, lay.rows)
        if sel <= offset then offset = sel - 1 end
        if sel > offset + rows then offset = sel - rows end
        local maxOff = math.max(0, n - rows)
        if offset > maxOff then offset = maxOff end
        if offset < 0 then offset = 0 end
    end

    local function rescan()
        scan()
        say("已扫描: " .. #songs .. " 首")
    end

    local function draw(g)
        local w, h = g.w, g.h
        if w < 6 or h < 4 then return end
        g.clear(colors.black)
        local compact = h < 10
        local listTop = compact and 2 or 3
        local rows = math.max(1, h - listTop)
        lay.top, lay.rows, lay.w, lay.h = listTop, rows, w, h
        local s = currentSong()
        local showMsg = msg and os.clock() < (msgUntil or 0)

        -- 标题行
        if compact and showMsg then
            g.pad(1, 1, w, " " .. msg, colors.red, colors.black)
        elseif playing and s then
            g.pad(1, 1, w, " ♪ " .. tostring(s.label or s.name), colors.black, colors.green)
        else
            g.pad(1, 1, w, " 音乐播放器 · " .. dir, colors.white, colors.blue)
        end

        -- 状态行
        if not compact then
            if showMsg then
                g.pad(2, 2, w - 2, " " .. msg, colors.red, colors.black)
            else
                local st = " 音量 " .. string.format("%.1f", volume) .. "  扬声器 " .. #speakers
                if #songs > 0 then st = st .. "  曲 " .. (cur or 0) .. "/" .. #songs end
                if playing then
                    local pct = 0
                    if s and s.size and s.size > 0 then
                        pct = math.floor(math.min(1, readBytes / s.size) * 100)
                    end
                    st = st .. "  播放 " .. pct .. "%"
                else
                    st = st .. "  已停止"
                end
                g.pad(2, 2, w - 2, st, colors.lightGray, colors.black)
            end
        end

        -- 歌曲列表
        if #songs == 0 then
            local txt = "没有歌曲"
            if not fs.exists(dir) then txt = "没有 " .. dir .. " 目录" end
            g.pad(1, listTop, w, " " .. txt, colors.gray, colors.black)
            if not compact then
                g.pad(1, listTop + 1, w, " 把 .dfpwm 放进 " .. dir .. " 试试", colors.gray, colors.black)
            end
        else
            ensureVisible()
            lay.sb = #songs > rows
            local rowW = w - (lay.sb and 1 or 0)
            lay.rowW = rowW
            for i = 1, rows do
                local idx = offset + i
                local song = songs[idx]
                local y = listTop + i - 1
                if song then
                    local isCur = (cur == idx and playing)
                    local isSel = (sel == idx)
                    local bg, fg = colors.black, colors.white
                    if isCur then
                        bg, fg = colors.green, colors.black
                    elseif isSel then
                        bg, fg = colors.lightGray, colors.black
                    elseif not song.ok then
                        fg = colors.gray
                    end
                    g.pad(1, y, rowW, "", fg, bg)
                    g.put(1, y, isCur and "*" or (isSel and ">" or " "), fg, bg)
                    local sizeTxt = fmtSize(song.size)
                    local showSize = rowW >= 22
                    local rightW = showSize and (UI.clen(sizeTxt) + 1) or 0
                    local labelW = rowW - 1 - rightW
                    if labelW < 2 then labelW = 2 end
                    local line = tostring(song.label or song.name)
                    if not song.ok then line = line .. " (转)" end
                    g.pad(2, y, labelW, line, fg, bg)
                    if showSize then
                        g.put(rowW - UI.clen(sizeTxt) + 1, y, sizeTxt, fg, bg)
                    end
                else
                    g.pad(1, y, rowW, "", colors.white, colors.black)
                end
            end
            -- 滚动条
            if lay.sb then
                local trackH = rows
                local thumbH = math.max(1, math.floor(trackH * rows / #songs))
                local maxOff = #songs - rows
                local thumbTop = 0
                if maxOff > 0 then
                    thumbTop = math.floor((offset / maxOff) * (trackH - thumbH) + 0.5)
                end
                for i = 0, trackH - 1 do
                    local on = (i >= thumbTop and i < thumbTop + thumbH)
                    g.pad(w, listTop + i, 1, " ", colors.white, on and colors.lightGray or colors.gray)
                end
            end
        end

        -- 底部按钮
        local buttons
        if w < 40 then
            buttons = {
                { "上", colors.lime, colors.black, "prev" },
                { "停", colors.red, colors.white, "stop" },
                { "下", colors.lime, colors.black, "next" },
                { "-", colors.gray, colors.white, "vol-" },
                { "+", colors.gray, colors.white, "vol+" },
                { "刷", colors.gray, colors.white, "rescan" },
            }
        else
            buttons = {
                { "上首", colors.lime, colors.black, "prev" },
                { "停止", colors.red, colors.white, "stop" },
                { "下首", colors.lime, colors.black, "next" },
                { "音量-", colors.gray, colors.white, "vol-" },
                { "音量+", colors.gray, colors.white, "vol+" },
                { "刷新", colors.gray, colors.white, "rescan" },
            }
        end
        g.pad(1, h, w, "", colors.white, colors.black)
        local bx = 1
        for _, b in ipairs(buttons) do
            local bw = UI.clen("[" .. b[1] .. "]")
            if bx + bw - 1 <= w then
                g.button(bx, h, b[1], b[2], b[3], b[4])
                bx = bx + bw + 1
            end
        end
    end

    local function touch(x, y)
        if y >= lay.top and y <= lay.top + lay.rows - 1 then
            if lay.sb and x > lay.rowW then
                local maxOff = math.max(0, #songs - lay.rows)
                if maxOff > 0 then
                    local rel = (y - lay.top) / math.max(1, lay.rows - 1)
                    if rel < 0 then rel = 0 elseif rel > 1 then rel = 1 end
                    offset = math.floor(rel * maxOff + 0.5)
                end
                return
            end
            local idx = offset + (y - lay.top) + 1
            local song = songs[idx]
            if not song then return end
            sel = idx
            if song.ok then
                if cur == idx and playing then
                    stopSong()
                else
                    openSong(idx)
                end
            else
                say("这格式不能直接播, 先转成 .dfpwm")
            end
        end
    end

    local function key(k)
        local n = #songs
        if k == keys.up then
            if n > 0 then sel = (sel > 1) and (sel - 1) or n; ensureVisible() end
        elseif k == keys.down then
            if n > 0 then sel = (sel < n) and (sel + 1) or 1; ensureVisible() end
        elseif k == keys.pageUp then
            if n > 0 then sel = math.max(1, sel - lay.rows); ensureVisible() end
        elseif k == keys.pageDown then
            if n > 0 then sel = math.min(n, sel + lay.rows); ensureVisible() end
        elseif k == keys.enter or k == keys.numPadEnter then
            local song = songs[sel]
            if song and song.ok then
                if cur == sel and playing then stopSong() else openSong(sel) end
            elseif song then
                say("这格式不能直接播, 先转成 .dfpwm")
            end
        elseif k == keys.space then
            stopSong()
        elseif k == keys.left then
            local idx = prevPlayable(cur or 1)
            if idx then openSong(idx) end
        elseif k == keys.right then
            local idx = nextPlayable(cur or 0)
            if idx then openSong(idx) end
        elseif k == keys.equals then
            setVolume(0.5)
        elseif k == keys.minus then
            setVolume(-0.5)
        elseif k == keys.r then
            rescan()
        end
    end

    local function action(a)
        if a == "prev" then
            local idx = prevPlayable(cur or 1)
            if idx then openSong(idx) end
        elseif a == "stop" then
            stopSong()
        elseif a == "next" then
            local idx = nextPlayable(cur or 0)
            if idx then openSong(idx) end
        elseif a == "vol-" then
            setVolume(-0.5)
        elseif a == "vol+" then
            setVolume(0.5)
        elseif a == "rescan" then
            rescan()
        end
    end

    local function tick()
        pump()
    end

    local function event(e)
        if e == "speaker_audio_empty" then
            pump()
        elseif e == "peripheral" or e == "peripheral_detach" then
            speakers = findSpeakers()
            if playing and #speakers == 0 then
                say("扬声器断开了")
                stopSong()
            elseif playing then
                sendPending()
            end
        end
    end

    local function close()
        stopSong()
    end

    scan()
    updateTitle()

    return {
        title = "音乐",
        draw = draw,
        action = action,
        touch = touch,
        key = key,
        tick = tick,
        event = event,
        close = close,
    }
end

return M
