-- ============================================================
--  LomsOS 一键安装器
--  在空电脑上输入 (版本号固定, 避免 CDN 缓存到旧文件):
--    wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.2.0/install.lua
--  或者用镜像:
--    wget run https://cdn.jsdelivr.net/gh/737max6/LomsOS@v1.2.0/install.lua
--  装完输入 reboot 进入 LomsOS
-- ============================================================

local VERSION = "1.2.0"

local MIRRORS = {
    "https://raw.githubusercontent.com/737max6/LomsOS/v" .. VERSION .. "/",
    "https://cdn.jsdelivr.net/gh/737max6/LomsOS@v" .. VERSION .. "/",
    "https://fastly.jsdelivr.net/gh/737max6/LomsOS@v" .. VERSION .. "/",
}

local FILES = {
    "startup.lua",
    "README.txt",
    "os/apps.lua",
    "os/auth.lua",
    "os/config.txt",
    "os/main.lua",
    "os/ui.lua",
    "os/wm.lua",
    "apps/_template.lua",
    "apps/about.lua",
    "apps/files.lua",
    "apps/music.lua",
    "apps/notepad.lua",
    "apps/terminal.lua",
}

local function fail(msg)
    print("")
    print("安装失败: " .. tostring(msg))
    print("电脑没有被修改。")
end

if not http then
    print("HTTP API 被禁用了, 无法在线安装。")
    print("请在 CC: Tweaked 配置里开启 HTTP, 或者手动下载 LomsOS-v1.2.zip 解压。")
    return
end

local function download(url)
    local ok, res = pcall(http.get, url)
    if not ok or not res then return nil end
    local ok2, body = pcall(res.readAll)
    pcall(res.close)
    if not ok2 or type(body) ~= "string" or body == "" then return nil end
    return body
end

-- 先找能用的镜像
local base = nil
for _, m in ipairs(MIRRORS) do
    write("连接 " .. m .. " ... ")
    local body = download(m .. "os/main.lua")
    if body then
        base = m
        print("OK")
        break
    end
    print("失败")
end
if not base then
    print("")
    print("所有镜像都连不上。请确认:")
    print("  1. 电脑的 HTTP API 已开启")
    print("  2. 能访问外网 (raw.githubusercontent.com 在国内可能不通, 会试 jsDelivr)")
    print("  3. 也可以手动下载 LomsOS-v1.2.zip 解压到电脑目录")
    return
end

-- 先把所有文件下载到内存, 全部成功再写盘
local contents = {}
for i, rel in ipairs(FILES) do
    local body = download(base .. rel)
    if not body then
        fail("下载失败: " .. rel)
        return
    end
    contents[rel] = body
    write(("[%d/%d] %s\n"):format(i, #FILES, rel))
end

-- 如果已有 startup.lua, 先备份
if fs.exists("/startup.lua") then
    local ok = pcall(function()
        local h = fs.open("/startup.lua", "r")
        if not h then return end
        local old = h.readAll() or ""
        h.close()
        local b = fs.open("/startup.lua.bak", "w")
        if b then
            b.write(old)
            b.close()
            print("已把旧的 startup.lua 备份为 startup.lua.bak")
        end
    end)
    if not ok then print("(备份旧 startup.lua 失败, 继续安装)") end
end

for _, d in ipairs({ "/os", "/apps" }) do
    if not fs.exists(d) then
        local ok, err = pcall(fs.makeDir, d)
        if not ok then fail("无法创建目录 " .. d .. ": " .. tostring(err)); return end
    end
end

for _, rel in ipairs(FILES) do
    local ok, err = pcall(function()
        local h = fs.open("/" .. rel, "w")
        if not h then error("打不开文件") end
        h.write(contents[rel])
        h.close()
    end)
    if not ok then
        fail("写入失败: " .. rel .. " (" .. tostring(err) .. ")")
        return
    end
end

print("")
print("LomsOS v1.2 安装完成!")
print("输入 reboot 重启, 开机就会自动进入 LomsOS")
