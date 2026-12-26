-- /os/auth.lua  LomsOS · 用户系统 (root / user)
-- 全局单例: 所有 dofile 拿到的都是同一份 (存在 __CCOS_AUTH)
if __CCOS_AUTH then return __CCOS_AUTH end

local A = {}
__CCOS_AUTH = A

A.USERS_FILE = "/os/users.dat"
A.HOME = { root = "/home/root", user = "/home/user" }
A.user = "root"

local data = { root = "", user = "", sudo = "", allow_user_lua = "0" }

local function toHex(n)
    n = math.floor(tonumber(n) or 0)
    if n == 0 then return "00000000" end
    local h = "0123456789abcdef"
    local out = {}
    while n > 0 do
        local d = n % 16
        out[#out + 1] = h:sub(d + 1, d + 1)
        n = math.floor(n / 16)
    end
    while #out < 8 do out[#out + 1] = "0" end
    local s = ""
    for i = #out, 1, -1 do s = s .. out[i] end
    return s
end

-- 简单哈希(不是加密): 每个密码单独加盐，存的是哈希不是明文
local function rawHash(pw, salt)
    local s = tostring(salt or "ccos") .. ":" .. tostring(pw) .. ":ccos-user-system"
    local h1, h2 = 7, 5381
    for i = 1, #s do
        local b = s:byte(i)
        h1 = (h1 * 131 + b + i) % 2147483647
        h2 = (h2 * 33 + b) % 2147483647
    end
    return toHex(h1) .. toHex(h2)
end

function A.load()
    data = { root = "", user = "", sudo = "", allow_user_lua = "0" }
    pcall(function()
        if not fs.exists(A.USERS_FILE) then return end
        local h = fs.open(A.USERS_FILE, "r")
        if not h then return end
        local txt = h.readAll() or ""
        h.close()
        for line in txt:gmatch("[^\r\n]+") do
            local k, v = line:match("^([%w_]+)=(.*)$")
            if k then data[k] = v end
        end
    end)
end

function A.save()
    pcall(function()
        local h = fs.open(A.USERS_FILE, "w")
        if not h then return end
        h.write("root=" .. tostring(data.root or "") .. "\n")
        h.write("user=" .. tostring(data.user or "") .. "\n")
        h.write("sudo=" .. tostring(data.sudo or "") .. "\n")
        h.write("allow_user_lua=" .. tostring(data.allow_user_lua or "0") .. "\n")
        h.close()
    end)
end
A.reload = A.load

-- ---------- 会话 ----------
function A.setUser(u)
    if u == "root" or u == "user" then A.user = u end
end
function A.username() return A.user end
function A.isRoot(priv)
    return priv and true or (A.user == "root")
end

-- ---------- 密码 ----------
-- root 的密码 = sudo 密码: 设 sudo 密码时同时设 root 密码; 改 root 密码时也同步 sudo
function A.hasPassword(u)
    if u == "root" then
        local r = type(data.root) == "string" and data.root ~= ""
        local s = type(data.sudo) == "string" and data.sudo ~= ""
        return r or s
    end
    return type(data[u]) == "string" and data[u] ~= ""
end
function A.checkPassword(u, pw)
    if u == "root" then
        if type(data.root) == "string" and data.root ~= "" then
            return rawHash(pw or "", "root") == data.root
        end
        if type(data.sudo) == "string" and data.sudo ~= "" then
            return rawHash(pw or "", "sudo") == data.sudo
        end
        return true
    end
    if not A.hasPassword(u) then return true end
    return rawHash(pw or "", u) == data[u]
end
function A.setPassword(u, pw)
    if u ~= "root" and u ~= "user" then return false end
    if pw == nil or pw == "" then return false end
    data[u] = rawHash(pw, u)
    if u == "root" then
        data.sudo = rawHash(pw, "sudo")
    end
    A.save()
    return true
end
function A.needsLogin()
    return data.root ~= "" or data.user ~= ""
end

-- sudo: 第一次使用时设置一个新密码 (同时就是 root 密码), 之后每次要输
function A.sudoHasPassword()
    return type(data.sudo) == "string" and data.sudo ~= ""
end
function A.sudoCheck(pw)
    return A.sudoHasPassword() and rawHash(pw or "", "sudo") == data.sudo
end
function A.sudoSetPassword(pw)
    if pw == nil or pw == "" then return false end
    data.sudo = rawHash(pw, "sudo")
    data.root = rawHash(pw, "root")
    A.save()
    return true
end

-- ---------- 普通用户运行 .lua 的许可 (root 可开关) ----------
function A.allowUserLua()
    return data.allow_user_lua == "1"
end
function A.setAllowUserLua(v)
    data.allow_user_lua = v and "1" or "0"
    A.save()
end

-- ---------- 路径权限 ----------
function A.norm(p)
    if type(p) ~= "string" or p == "" then return "/" end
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

function A.inHome(p)
    p = A.norm(p)
    local h = A.HOME.user
    return p == h or p:sub(1, #h + 1) == h .. "/"
end

-- root (或通过 sudo 获得权限时 priv=true) 什么都能写;
-- user 只能改 /home/user 里面的东西 (所以也不能装软件到 /apps)
function A.canWrite(p, priv)
    if A.isRoot(priv) then return true end
    return A.inHome(p)
end

function A.canDelete(p, priv)
    if A.isRoot(priv) then return true end
    p = A.norm(p)
    if p == A.HOME.user then return false end
    return A.inHome(p)
end

function A.canRead()
    return true
end

function A.canRunLua(priv)
    if A.isRoot(priv) then return true end
    return A.allowUserLua()
end

function A.home()
    if A.user == "root" then return "/" end
    return A.HOME.user
end

A.load()
return A
