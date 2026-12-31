-- /apps/terminal.lua  终端 (内置常用命令)
local UI = dofile("/os/ui.lua")
local AUTH = dofile("/os/auth.lua")

local M = {}
M.id = "terminal"
M.name = "终端"
M.icon = "T"
M.width = 50
M.height = 18

local function fmtSize(n)
    n = tonumber(n) or 0
    if n < 1024 then return n .. "B" end
    if n < 1024 * 1024 then return string.format("%.1fK", n / 1024) end
    return string.format("%.1fM", n / 1024 / 1024)
end

local function tokenize(s)
    local out, i = {}, 1
    while i <= #s do
        local c = s:sub(i, i)
        if c:match("%s") then
            i = i + 1
        elseif c == '"' then
            local j = s:find('"', i + 1, true)
            if j then
                out[#out + 1] = s:sub(i + 1, j - 1)
                i = j + 1
            else
                out[#out + 1] = s:sub(i + 1)
                i = #s + 1
            end
        else
            local j = i
            while j <= #s and not s:sub(j, j):match("%s") do j = j + 1 end
            out[#out + 1] = s:sub(i, j - 1)
            i = j
        end
    end
    return out
end

local function locked(p)
    if p == "/startup.lua" then return true end
    return false
end

local function deleteTree(p)
    local okd, d = pcall(fs.isDir, p)
    if okd and d then
        local okl, kids = pcall(fs.list, p)
        if okl and type(kids) == "table" then
            for _, k in ipairs(kids) do
                local child = (p == "/") and ("/" .. k) or (p .. "/" .. k)
                if not deleteTree(child) then return false end
            end
        end
    end
    local ok, res = pcall(fs.delete, p)
    if not ok then return false end
    if res == false then return false end
    return true
end

local function wrapLine(s, w)
    local res = {}
    if w < 1 then return res end
    s = tostring(s)
    if s == "" then return { "" } end
    local cur, i, cells = "", 1, 0
    while i <= #s do
        local cp, len = UI.decodeAt(s, i)
        if not cp then break end
        local cw = UI.isWide(cp) and 2 or 1
        if cells + cw > w and cur ~= "" then
            res[#res + 1] = cur
            cur = ""
            cells = 0
        end
        cur = cur .. s:sub(i, i + len - 1)
        cells = cells + cw
        i = i + len
    end
    if cur ~= "" or #res == 0 then res[#res + 1] = cur end
    return res
end

function M.new(ctx, params)
    local cwd = "/"
    if type(params) == "string" and fs.exists(params) then
        local okd, d = pcall(fs.isDir, params)
        if okd and d then cwd = params end
    end
    local out = {}
    local input = ""
    local cur = 0 -- 光标在 input 里的字符位置 (前面有几个字符)
    local hist = {}
    local hidx = 0
    local scroll = 0
    local viewH = 10
    local sbW = 0
    local maxScroll = 0
    local lastW = 32

    local function say(s) out[#out + 1] = tostring(s) end
    local function promptStr() return AUTH.username() .. ":" .. cwd .. "> " end

    -- cur 个字符之后, 在 input 里的字节位置 (1-based)
    local function inByte(n)
        local i = 1
        for _ = 1, n do
            local cp, len = UI.decodeAt(input, i)
            if not cp then break end
            i = i + len
        end
        return i
    end

    -- 在光标处插入文字 (粘贴 / 打字都走这里)
    local function insertText(text)
        if type(text) ~= "string" or text == "" then return end
        text = text:gsub("[\r\n\t]", " "):gsub("[%z\1-\31\127]", "")
        if text == "" then return end
        local chars = UI.chars(text)
        while #chars > 0 and UI.clen(input) + UI.clen(table.concat(chars)) > 200 do
            table.remove(chars)
        end
        text = table.concat(chars)
        if text == "" then return end
        local b = inByte(cur)
        input = input:sub(1, b - 1) .. text .. input:sub(b)
        cur = cur + #chars
    end

    local function resolve(p)
        if p == nil or p == "" then return cwd end
        if p:sub(1, 1) ~= "/" then
            p = (cwd == "/" and "" or cwd) .. "/" .. p
        end
        local parts = {}
        for seg in p:gmatch("[^/]+") do
            if seg == ".." then
                table.remove(parts)
            elseif seg ~= "." then
                parts[#parts + 1] = seg
            end
        end
        if #parts == 0 then return "/" end
        return "/" .. table.concat(parts, "/")
    end

    local function readFile(path)
        local h = fs.open(path, "r")
        if not h then return nil end
        local t = h.readAll() or ""
        h.close()
        return t
    end

    local function execute(raw, priv)
        local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
        if line == "" then return end
        if not priv then
            say(promptStr() .. line)
            if #hist == 0 or hist[#hist] ~= line then
                hist[#hist + 1] = line
            end
            hidx = #hist + 1
            scroll = 0
        end

        -- sudo: 不带命令 = 切换到 root; 带命令 = 以 root 身份执行一次
        local first = line:match("^(%S+)")
        if first == "sudo" then
            local rest = line:sub(5):gsub("^%s+", "")
            local switchOnly = (rest == "")
            if AUTH.isRoot(priv) then
                if switchOnly then
                    say("已经是 root")
                else
                    execute(rest, true)
                end
                return
            end
            local function doPriv()
                if switchOnly then
                    AUTH.setUser("root")
                    say("已切换为: root")
                else
                    execute(rest, true)
                end
            end
            if not AUTH.sudoHasPassword() then
                ctx.prompt("首次使用 sudo: 设置新密码", "", function(pw1)
                    if not pw1 or pw1 == "" then
                        say("已取消 (密码不能为空)")
                        return
                    end
                    ctx.prompt("再输入一次新密码", "", function(pw2)
                        if pw1 ~= pw2 then
                            say("两次密码不一致, 已取消")
                            return
                        end
                        AUTH.sudoSetPassword(pw1)
                        say("sudo 密码已设置 (同时就是 root 密码, 以后每次都要输入)")
                        doPriv()
                    end, true)
                end, true)
            else
                ctx.prompt("输入 sudo 密码", "", function(pw)
                    if AUTH.sudoCheck(pw or "") then
                        doPriv()
                    else
                        say("sudo 密码错误")
                    end
                end, true)
            end
            return
        end

        -- > / >> 重定向 (对 echo 生效)
        local redirOp, redirTarget
        local cut = line:find(" >> ", 1, true)
        if cut then
            redirOp = ">>"
            redirTarget = line:sub(cut + 4)
            line = line:sub(1, cut - 1)
        else
            cut = line:find(" > ", 1, true)
            if cut then
                redirOp = ">"
                redirTarget = line:sub(cut + 3)
                line = line:sub(1, cut - 1)
            end
        end
        redirTarget = redirTarget and redirTarget:gsub("^%s+", ""):gsub("%s+$", "")

        local args = tokenize(line)
        local cmd = args[1] or ""
        local a2 = args[2]

        if cmd == "help" or cmd == "?" then
            say("命令:")
            say("  ls [目录]         列出文件")
            say("  cd <目录>         切换目录")
            say("  pwd               显示当前目录")
            say("  cat <文件>        显示文件内容")
            say("  mkdir <目录>      新建目录")
            say("  touch <文件>      新建空文件")
            say("  rm <路径>         删除文件/空目录")
            say("  mv <a> <b>        改名/移动")
            say("  cp <a> <b>        复制文件")
            say("  echo <文字>       输出 (可 > 或 >> 到文件)")
            say("  apps              列出应用")
            say("  open <应用> [参数]  打开应用")
            say("  run <文件.lua>    运行脚本 (user 需 root 开放)")
            say("  whoami            当前用户")
            say("  su <用户>         切换用户 (root/user)")
            say("  logout            重新登录")
            say("  passwd [用户]     设置密码")
            say("  sudo <命令>       以 root 身份执行一次")
            say("  sudo              (不带命令) 切换到 root")
            say("  allowlua on|off   允许/禁止 user 运行 .lua (root)")
            say("  clear             清屏")
            say("  date              日期时间")
            say("  id                电脑信息")
            say("  exit              关闭终端")
            say("编辑: ←→ 移动  Home/End  Ctrl+A 行首  Ctrl+E 行尾  Ctrl+U 清空")
            say("      Ctrl+C 取消输入  Ctrl+V 粘贴  Backspace/Delete 删除")
        elseif cmd == "ls" or cmd == "dir" then
            local target = resolve(a2)
            if not fs.exists(target) then
                say("没有这个文件或目录: " .. target)
            elseif not fs.isDir(target) then
                say(target)
            else
                local ok, names = pcall(fs.list, target)
                if not ok or type(names) ~= "table" then
                    say("读取失败")
                else
                    table.sort(names, function(x, y) return x:lower() < y:lower() end)
                    if #names == 0 then say("(空)") end
                    for _, n in ipairs(names) do
                        local full = (target == "/" and "/" or target .. "/") .. n
                        local okd, d = pcall(fs.isDir, full)
                        if okd and d then
                            say(n .. "/")
                        else
                            local size = 0
                            pcall(function() size = fs.getSize(full) or 0 end)
                            say(n .. "  " .. fmtSize(size))
                        end
                    end
                end
            end
        elseif cmd == "cd" then
            local target = resolve(a2 or "/")
            local okd, d = pcall(fs.isDir, target)
            if okd and d then
                cwd = target
            else
                say("没有这个目录: " .. target)
            end
        elseif cmd == "pwd" then
            say(cwd)
        elseif cmd == "cat" or cmd == "type" then
            if not a2 then
                say("用法: cat <文件>")
            else
                local target = resolve(a2)
                local txt = readFile(target)
                if txt == nil then
                    say("打不开: " .. target)
                else
                    local count = 0
                    for ln in (txt .. "\n"):gmatch("([^\n]*)\n") do
                        ln = ln:gsub("\r$", "")
                        say(ln)
                        count = count + 1
                        if count >= 200 then
                            say("... (太长, 只显示前 200 行)")
                            break
                        end
                    end
                end
            end
        elseif cmd == "mkdir" then
            if not a2 then
                say("用法: mkdir <目录>")
            else
                local target = resolve(a2)
                if not AUTH.canWrite(target, priv) then
                    say("权限不足: 普通用户只能修改 /home/user 里的文件")
                else
                    local ok, err = pcall(fs.makeDir, target)
                    if ok then say("已新建目录: " .. target)
                    else say("失败: " .. tostring(err)) end
                end
            end
        elseif cmd == "touch" then
            if not a2 then
                say("用法: touch <文件>")
            else
                local target = resolve(a2)
                if not AUTH.canWrite(target, priv) then
                    say("权限不足: 普通用户只能修改 /home/user 里的文件")
                else
                    local ok, res = pcall(function()
                        local h = fs.open(target, "w")
                        if not h then return false end
                        h.close()
                        return true
                    end)
                    if ok and res then say("已新建文件: " .. target)
                    else say("失败") end
                end
            end
        elseif cmd == "rm" or cmd == "del" then
            if not a2 then
                say("用法: rm <路径>")
            else
                local target = resolve(a2)
                if locked(target) then
                    say("受保护, 不能删除")
                elseif not AUTH.canDelete(target, priv) then
                    say("权限不足: 普通用户只能删除 /home/user 里的文件")
                elseif not fs.exists(target) then
                    say("不存在: " .. target)
                else
                    local ok, done = pcall(deleteTree, target)
                    if ok and done then
                        say("已删除: " .. target)
                        if target == "/os" then
                            say("系统文件夹已删除, 重装后才能再次启动 LomsOS")
                        end
                    else
                        say("失败: " .. tostring(done))
                    end
                end
            end
        elseif cmd == "mv" or cmd == "move" then
            if not a2 or not args[3] then
                say("用法: mv <a> <b>")
            else
                local from, to = resolve(a2), resolve(args[3])
                if locked(from) then
                    say("受保护, 不能移动")
                elseif not AUTH.canDelete(from, priv) then
                    say("权限不足: 普通用户只能移动 /home/user 里的文件")
                elseif not AUTH.canWrite(to, priv) then
                    say("权限不足: 普通用户只能移到 /home/user 里")
                elseif not fs.exists(from) then
                    say("不存在: " .. from)
                else
                    local ok, err = pcall(fs.move, from, to)
                    if ok then say("已移动: " .. from .. " -> " .. to)
                    else say("失败: " .. tostring(err)) end
                end
            end
        elseif cmd == "cp" or cmd == "copy" then
            if not a2 or not args[3] then
                say("用法: cp <源文件> <目标>")
            else
                local from, to = resolve(a2), resolve(args[3])
                local okd, dfrom = pcall(fs.isDir, from)
                if okd and dfrom then
                    say("只支持复制文件")
                else
                    local txt = readFile(from)
                    if txt == nil then
                        say("打不开: " .. from)
                    elseif locked(to) then
                        say("受保护, 不能覆盖")
                    elseif not AUTH.canWrite(to, priv) then
                        say("权限不足: 普通用户只能写到 /home/user")
                    else
                        local ok, res = pcall(function()
                            local h = fs.open(to, "w")
                            if not h then return false end
                            h.write(txt)
                            h.close()
                            return true
                        end)
                        if ok and res then say("已复制: " .. from .. " -> " .. to)
                        else say("失败") end
                    end
                end
            end
        elseif cmd == "echo" then
            local text = table.concat(args, " ", 2)
            if redirTarget then
                local target = resolve(redirTarget)
                if locked(target) then
                    say("受保护")
                elseif not AUTH.canWrite(target, priv) then
                    say("权限不足: 普通用户只能写到 /home/user")
                else
                    local ok, res = pcall(function()
                        local old = ""
                        if redirOp == ">>" then old = readFile(target) or "" end
                        local h = fs.open(target, "w")
                        if not h then return false end
                        h.write(old .. text .. "\n")
                        h.close()
                        return true
                    end)
                    if ok and res then say("已写入: " .. target)
                    else say("写入失败") end
                end
            else
                say(text)
            end
        elseif cmd == "apps" then
            local ok, names = pcall(fs.list, "/apps")
            if ok and type(names) == "table" then
                table.sort(names)
                for _, n in ipairs(names) do
                    if n:match("%.lua$") and n:sub(1, 1) ~= "_" then
                        say("  " .. (n:gsub("%.lua$", "")))
                    end
                end
            end
        elseif cmd == "open" then
            if not a2 then
                say("用法: open <应用> [参数]")
            else
                local id = a2:gsub("%.lua$", "")
                local ok, win = pcall(ctx.openApp, id, args[3])
                if not (ok and win) then say("打不开应用: " .. a2) end
            end
        elseif cmd == "run" or cmd == "lua" then
            if not a2 then
                say("用法: run <文件.lua>")
            else
                local target = resolve(a2)
                if not target:match("%.lua$") then
                    say("只能运行 .lua 文件")
                elseif not AUTH.canRunLua(priv) then
                    say("权限不足: 普通用户不能运行 .lua 文件 (root 可用 allowlua on 开放)")
                elseif not fs.exists(target) then
                    say("不存在: " .. target)
                else
                    local okd, d = pcall(fs.isDir, target)
                    if okd and d then
                        say("这是目录")
                    else
                        local f, err = loadfile(target)
                        if not f then
                            say("加载失败: " .. tostring(err))
                        else
                            local oldPrint = print
                            print = function(...)
                                local n = select("#", ...)
                                local parts = {}
                                for i = 1, n do parts[i] = tostring((select(i, ...))) end
                                say(table.concat(parts, "\t"))
                            end
                            local ok, err2 = pcall(f)
                            print = oldPrint
                            if not ok then say("运行出错: " .. tostring(err2)) end
                        end
                    end
                end
            end
        elseif cmd == "whoami" then
            say(AUTH.username() .. (AUTH.username() == "root" and " (管理员)" or " (普通用户)"))
        elseif cmd == "su" then
            local target = a2 or (AUTH.username() == "root" and "user" or "root")
            if target ~= "root" and target ~= "user" then
                say("未知用户: " .. tostring(target))
            elseif target == AUTH.username() then
                say("已经是 " .. target)
            elseif target == "root" and not AUTH.hasPassword("root") then
                say("root 还没有设置密码, 不能直接切换 (先用 root 登录并 passwd root 设置)")
            elseif not AUTH.hasPassword(target) then
                AUTH.setUser(target)
                say("已切换为: " .. target)
            else
                ctx.prompt("输入 " .. target .. " 的密码", "", function(pw)
                    if AUTH.checkPassword(target, pw or "") then
                        AUTH.setUser(target)
                        say("已切换为: " .. target)
                    else
                        say("密码错误")
                    end
                end, true)
            end
        elseif cmd == "logout" then
            ctx.logout()
        elseif cmd == "passwd" then
            local target = a2 or AUTH.username()
            if target ~= "root" and target ~= "user" then
                say("未知用户: " .. tostring(target))
            elseif target ~= AUTH.username() and not AUTH.isRoot(priv) then
                say("权限不足: 只能改自己的密码 (root 可改别人的)")
            else
                ctx.prompt("为 " .. target .. " 设置新密码", "", function(pw1)
                    if not pw1 or pw1 == "" then
                        say("已取消 (密码不能为空)")
                        return
                    end
                    ctx.prompt("再输入一次新密码", "", function(pw2)
                        if pw1 ~= pw2 then
                            say("两次密码不一致, 已取消")
                            return
                        end
                        AUTH.setPassword(target, pw1)
                        say("已设置 " .. target .. " 的密码")
                    end, true)
                end, true)
            end
        elseif cmd == "allowlua" then
            if not AUTH.isRoot(priv) then
                say("权限不足: 需要 root (可用 sudo allowlua on)")
            elseif a2 == "on" then
                AUTH.setAllowUserLua(true)
                say("已允许普通用户运行 .lua 文件")
            elseif a2 == "off" then
                AUTH.setAllowUserLua(false)
                say("已禁止普通用户运行 .lua 文件")
            else
                say("当前状态: " .. (AUTH.allowUserLua() and "允许" or "禁止") .. "  (用法: allowlua on|off)")
            end
        elseif cmd == "clear" or cmd == "cls" then
            out = {}
        elseif cmd == "date" or cmd == "time" then
            say(os.date("%Y-%m-%d %H:%M:%S"))
        elseif cmd == "id" then
            local label = os.getComputerLabel and os.getComputerLabel() or nil
            say("电脑 ID=" .. tostring(os.getComputerID()) .. "  标签=" .. tostring(label or "(无)") .. "  用户=" .. AUTH.username())
        elseif cmd == "reboot" then
            if not AUTH.isRoot(priv) then
                say("权限不足: 需要 root (可用 sudo reboot)")
            elseif os.reboot then
                os.reboot()
            else
                say("不支持")
            end
        elseif cmd == "shutdown" then
            if not AUTH.isRoot(priv) then
                say("权限不足: 需要 root (可用 sudo shutdown)")
            elseif os.shutdown then
                os.shutdown()
            else
                say("不支持")
            end
        elseif cmd == "exit" or cmd == "quit" then
            ctx.close()
        else
            say("未知命令: " .. cmd .. "  (输入 help 看帮助)")
        end
    end

    local function makeWrapped(width)
        local res = {}
        for _, ln in ipairs(out) do
            local parts = wrapLine(ln, width)
            for _, p in ipairs(parts) do res[#res + 1] = p end
        end
        return res
    end

    local function draw(gfx)
        local w, h = gfx.w, gfx.h
        if h < 3 or w < 4 then return end
        gfx.clear(colors.black)
        lastW = w
        viewH = h - 1
        local wrapped = makeWrapped(w)
        sbW = 0
        if #wrapped > viewH then
            local wrapped2 = makeWrapped(w - 1)
            if #wrapped2 > viewH then
                wrapped = wrapped2
                sbW = 1
            end
        end
        maxScroll = math.max(0, #wrapped - viewH)
        if scroll > maxScroll then scroll = maxScroll end
        if scroll < 0 then scroll = 0 end
        local textW = w - sbW
        local start = #wrapped - viewH - scroll + 1
        if start < 1 then start = 1 end
        for i = 0, viewH - 1 do
            local ln = wrapped[start + i]
            if ln then
                gfx.pad(1, i + 1, textW, ln, colors.lightGray, colors.black)
            end
        end
        -- 滚动条
        if sbW > 0 and maxScroll > 0 then
            local trackH = viewH
            local total = #wrapped
            local thumbH = math.max(1, math.floor(trackH * viewH / total))
            if thumbH > trackH then thumbH = trackH end
            local offset = maxScroll - scroll
            if offset < 0 then offset = 0 end
            local thumbTop = math.floor((offset / maxScroll) * (trackH - thumbH) + 0.5)
            for i = 0, trackH - 1 do
                local on = (i >= thumbTop and i < thumbTop + thumbH)
                gfx.pad(w, 1 + i, 1, " ", colors.white, on and colors.lightGray or colors.gray)
            end
        end
        -- 输入行 (支持光标位置)
        local prompt = promptStr()
        local maxCells = w - 1
        local pchars = UI.chars(prompt)
        local ichars = UI.chars(input)
        local all = {}
        for _, ch in ipairs(pchars) do all[#all + 1] = ch end
        for _, ch in ipairs(ichars) do all[#all + 1] = ch end
        local cursorIndex = #pchars + cur + 1
        if cursorIndex < 1 then cursorIndex = 1 end
        if cursorIndex > #all + 1 then cursorIndex = #all + 1 end
        local s = 1
        local pre = 0
        for i = 1, cursorIndex - 1 do pre = pre + UI.clen(all[i]) end
        while s < cursorIndex and pre > maxCells - 1 do
            pre = pre - UI.clen(all[s])
            s = s + 1
        end
        local used, disp = 0, {}
        for i = s, #all do
            local cw = UI.clen(all[i])
            if used + cw > maxCells then break end
            disp[#disp + 1] = all[i]
            used = used + cw
        end
        gfx.pad(1, h, w, table.concat(disp), colors.white, colors.black)
        local cx = pre + 1
        if cx < 1 then cx = 1 end
        if cx > w then cx = w end
        local cch = " "
        if cur < #ichars then
            local bpos = inByte(cur)
            local cp, len = UI.decodeAt(input, bpos)
            if cp then cch = input:sub(bpos, bpos + len - 1) end
        end
        gfx.put(cx, h, cch, colors.black, colors.white)
    end

    local function key(k, ctrl)
        if k == keys.leftCtrl or k == keys.rightCtrl then return end
        if ctrl then
            if k == keys.c then
                if input ~= "" then
                    say(promptStr() .. input .. "^C")
                else
                    say("^C")
                end
                input, cur = "", 0
                scroll = 0
                return
            elseif k == keys.a then
                cur = 0
                return
            elseif k == keys.e then
                cur = UI.nchars(input)
                return
            elseif k == keys.u then
                input, cur = "", 0
                return
            end
        end
        if k == keys.enter or k == keys.numPadEnter then
            execute(input)
            input, cur = "", 0
        elseif k == keys.backspace then
            if cur > 0 then
                local b = inByte(cur)
                local i = b - 1
                while i > 1 and input:byte(i) >= 0x80 and input:byte(i) < 0xC0 do i = i - 1 end
                input = input:sub(1, i - 1) .. input:sub(b)
                cur = cur - 1
            end
        elseif k == keys.delete then
            if cur < UI.nchars(input) then
                local b = inByte(cur)
                local cp, len = UI.decodeAt(input, b)
                if len then
                    input = input:sub(1, b - 1) .. input:sub(b + len)
                end
            end
        elseif k == keys.left then
            if cur > 0 then cur = cur - 1 end
        elseif k == keys.right then
            if cur < UI.nchars(input) then cur = cur + 1 end
        elseif k == keys.home then
            cur = 0
        elseif k == keys["end"] then
            cur = UI.nchars(input)
        elseif k == keys.up then
            if #hist > 0 then
                if hidx > 1 then hidx = hidx - 1 end
                input = hist[hidx] or ""
                cur = UI.nchars(input)
            end
        elseif k == keys.down then
            if #hist > 0 then
                if hidx < #hist then
                    hidx = hidx + 1
                    input = hist[hidx] or ""
                else
                    hidx = #hist + 1
                    input = ""
                end
                cur = UI.nchars(input)
            end
        elseif k == keys.pageUp then
            scroll = scroll + viewH
        elseif k == keys.pageDown then
            scroll = math.max(0, scroll - viewH)
        end
    end

    local function onChar(c)
        if not c or c == "" then return end
        local b = c:byte(1)
        if b < 0x20 or b == 0x7F then return end
        insertText(c)
    end

    local function onPaste(text)
        insertText(text)
    end

    -- 点右侧滚动条: 按位置跳转 (顶部 = 最旧, 底部 = 最新)
    local function touch(gx, gy)
        if sbW == 0 or maxScroll <= 0 then return end
        if gy < 1 or gy > viewH then return end
        if gx < lastW then return end
        local rel = (gy - 1) / math.max(1, viewH - 1)
        if rel < 0 then rel = 0 elseif rel > 1 then rel = 1 end
        local off = math.floor(rel * maxScroll + 0.5)
        scroll = maxScroll - off
    end

    return {
        title = "终端",
        draw = draw,
        touch = touch,
        key = key,
        char = onChar,
        paste = onPaste,
    }
end

return M
