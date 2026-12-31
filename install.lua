-- ============================================================
--  LomsOS 一键安装器
--  在空电脑上输入 (版本号固定, 避免 CDN 缓存到旧文件):
--    wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.2.1/install.lua
--  或者用镜像:
--    wget run https://cdn.jsdelivr.net/gh/737max6/LomsOS@v1.2.1/install.lua
--  装完输入 reboot 进入 LomsOS
-- ============================================================

local VERSION = "1.2.1"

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
    print("Installation Failed!: " .. tostring(msg))
    print("The computer has not been tampered with")
end

if not http then
    print("The HTTP API is disabled, online installation is not available")
    print("Please enable HTTP in the CC: Tweaked configuration, or manually download LomsOS-v1.2.1.zip and unzip it")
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
    write("Connecting to " .. m .. " ... ")
    local body = download(m .. "os/main.lua")
    if body then
        base = m
        print("OK")
        break
    end
    print("Failure")
end
if not base then
    print("")
    print("None of the mirrors are accessible. Please verify:")
    print("  1. The HTTP API is enabled")
    print("  2. The computer can access the internet (raw.githubusercontent.com might be blocked in some regions, try jsDelivr)")
    print("  3. You can also manually download LomsOS-v1.2.1.zip and extract it to the computer's directory")
    return
end

-- 先把所有文件下载到内存, 全部成功再写盘
local contents = {}
for i, rel in ipairs(FILES) do
    local body = download(base .. rel)
    if not body then
        fail("Download failed: " .. rel)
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
            print("Backed up the old startup.lua to startup.lua.bak")
        end
    end)
    if not ok then print("(Failed to back up the old startup.lua, continuing)") end
end

for _, d in ipairs({ "/os", "/apps" }) do
    if not fs.exists(d) then
        local ok, err = pcall(fs.makeDir, d)
        if not ok then fail("Unable to create directory " .. d .. ": " .. tostring(err)); return end
    end
end

for _, rel in ipairs(FILES) do
    local ok, err = pcall(function()
        local h = fs.open("/" .. rel, "w")
        if not h then error("Unable to open file") end
        h.write(contents[rel])
        h.close()
    end)
    if not ok then
        fail("Write failed: " .. rel .. " (" .. tostring(err) .. ")")
        return
    end
end

print("")
print("LomsOS v1.2.1 Installation Complete!")
print("Type reboot to restart, and LomsOS will boot automatically")
