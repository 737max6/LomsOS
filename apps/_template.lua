-- /apps/_template.lua
-- 应用模板 (下划线开头的文件不会被注册/显示)
--
-- 想加一个新软件: 在 /apps/ 里新建 xxx.lua, 照着下面写就行。
-- 文件返回值是一个表, 描述这个应用:
--
--   id      应用 id (字符串, 不写就用文件名)
--   name    显示名 (开始菜单 / 桌面图标 / 标题栏)
--   icon    图标字符 (1 个宽/窄字符, 显示成 [F] 这种)
--   width / height  窗口默认大小 (外框; 小屏幕会自动缩小)
--   desktop 设为 false 就不在桌面放图标 (默认 true)
--
--   new(ctx, params)  ->  返回一个"实例"表:
--        title   可选, 窗口标题 (之后也可以用 ctx.setTitle() 改)
--        draw(g)        每次重绘时调用, 用 g 画满整个内容区
--        action(a, x, y) 点击 g.hit()/g.button() 登记的点击区域
--        touch(x, y)    点击内容区其它位置 (本地坐标, 从内容区左上 1,1 开始)
--        key(k, ctrl)   键盘按键; ctrl=true 表示按住 Ctrl (Ctrl+V 走 paste, 不经过这里)
--        char(c)        输入的字符 (中文也能收到)
--        paste(text)    Ctrl+V / Cmd+V 粘贴进来的文字
--        onClose()      想阻止关闭时返回 false (比如"有未保存修改")
--        close()        窗口真的关闭时调用
--        tick()         每秒调用一次 (后台任务也会被调, 最小化时也调)
--        event(e,p1,p2,p3) 系统事件: speaker_audio_empty / peripheral / peripheral_detach
--
-- ctx 提供: ctx.close() / ctx.forceClose() / ctx.setTitle(t)
--           ctx.openApp(id [,params]) / ctx.notify(text)
--           ctx.prompt(标题, 初始值, function(text) end)     -- 输入对话框
--           ctx.confirm(文字, function() end)                -- 确认对话框
--           ctx.lang
--
-- 绘制对象 g (窗口内容区, 1-based 坐标; 超出自动裁剪):
--   g.w, g.h                 内容区宽高 (格)
--   g.clear(bg)              清屏
--   g.put(x, y, text, fg, bg)        画文本 (自动处理中文宽字符)
--   g.pad(x, y, w, text, fg, bg)     画文本并补满 w 格背景
--   g.fill(x, y, w, h, fg, bg)       填矩形
--   g.center(y, text, fg, bg)        居中一整行
--   g.hit(x, y, w, h, action)        登记点击区域 -> action(a)
--   g.button(x, y, label, bg, fg, action)  画 [label] 并登记点击, 返回宽度

local UI = dofile("/os/ui.lua")

local M = {}
M.id = "template"
M.name = "模板"
M.icon = "?"
M.width = 36
M.height = 12
M.desktop = false

function M.new(ctx, params)
    local clicks = 0

    local function draw(g)
        g.clear(colors.black)
        g.center(2, "Hello, LomsOS!", colors.cyan, colors.black)
        g.pad(2, 4, g.w - 3, "点了 " .. clicks .. " 次", colors.white, colors.black)
        g.button(2, g.h, "点我", colors.lime, colors.black, "click")
    end

    local function action(a)
        if a == "click" then clicks = clicks + 1 end
    end

    return { title = "模板", draw = draw, action = action }
end

return M
