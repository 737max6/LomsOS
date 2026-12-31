-- /apps/about.lua  关于
local UI = dofile("/os/ui.lua")

local M = {}
M.id = "about"
M.name = "关于"
M.icon = "i"
M.width = 42
M.height = 14

function M.new(ctx)
    local function draw(gfx)
        local w, h = gfx.w, gfx.h
        gfx.clear(colors.black)
        if h < 8 then
            gfx.center(1, "LomsOS v1.2.1", colors.cyan, colors.black)
            return
        end
        gfx.center(2, "LomsOS", colors.cyan, colors.black)
        gfx.center(3, "v1.2.1 — CC: Tweaked", colors.lightGray, colors.black)
        gfx.center(5, "窗口管理 / 文件管理 / 记事本 / 终端", colors.white, colors.black)
        gfx.center(7, "F3 开始菜单   Tab 切换窗口   F4 关闭窗口", colors.gray, colors.black)
        gfx.center(8, "标题栏: [-] 最小化  [+] 最大化  [x] 关闭", colors.gray, colors.black)
        gfx.center(9, "F6 最小化   F7 最大化/还原   F5 重扫应用", colors.gray, colors.black)
        gfx.center(10, "点标题栏拿起窗口, 再点一次放下", colors.gray, colors.black)
        gfx.center(11, "F2 保存 (记事本)   Ctrl+T 退出到命令行", colors.gray, colors.black)
        gfx.center(13, "应用目录: /apps   系统目录: /os", colors.lightGray, colors.black)
        gfx.center(h, "改编自开源, MIT 许可", colors.gray, colors.black)
    end
    return { title = "关于", draw = draw }
end

return M
