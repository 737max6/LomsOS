LomsOS v1.2.1 · 说明
=============================

一个跑在 CC: Tweaked 电脑上的图形桌面:
  · 桌面图标 + 底部任务栏 + 开始菜单
  · 多窗口 (可移动 / 最小化 / 最大化 / 关闭)
  · 文件管理器 (浏览/打开/新建/改名/删除)
  · 记事本 (编辑/保存文本文件)
  · 终端 (ls / cd / cat / mkdir / rm 等命令)
  · 应用接口 —— 以后往 /apps 里丢新 .lua 就是新软件

需要
----
  · CC: Tweaked 1.100+
  · 想显示中文必须装 CC UTF-8 Compat
  · 推荐接一块高级显示屏 (可以手点); 没有屏也能在电脑自己的屏幕上用

启动
----
电脑开机自动运行 /startup.lua -> /os/main.lua。
开机默认以 user (普通用户) 登录; 想用 root 在终端输入 sudo (见下)。
想回到 CraftOS 命令行: 按 Ctrl+T (程序结束, 回到 shell)。
想重新进入桌面: 输入 /os/main.lua 回车。

文件结构
--------
  /startup.lua          开机启动
  /os/ui.lua            文字排版 + 帧缓冲 + 绘制工具
  /os/wm.lua            窗口管理 / 任务栏 / 开始菜单 / 对话框
  /os/apps.lua          应用注册表 (扫描 /apps)
  /os/auth.lua          用户系统 (root / user, 密码, sudo, 权限)
  /os/users.dat         用户数据 (密码哈希 / sudo / allowlua), 自动生成
  /os/main.lua          启动与主循环
  /os/config.txt        配置: lang / monitor / scale
  /apps/files.lua       文件管理器
  /apps/notepad.lua     记事本
  /apps/terminal.lua    终端
  /apps/music.lua       音乐播放器
  /apps/about.lua       关于
  /apps/_template.lua   写应用用的模板和接口说明

操作
----
触摸屏 / 鼠标:
  · 点桌面图标 或 点底部 [菜单] 选应用
  · 开始菜单最下面有 [关机] / [重启] 两项, 点了会先确认, 再关机/重启电脑
  · 点窗口标题栏 -> 拿起窗口 (标题栏变橙色), 再点目标位置放下
      (鼠标在终端上时可以直接拖; 显示器触摸就点两下)
  · 标题栏右边三个按钮: [-] 最小化   [+] 最大化(再点还原)   [x] 关闭
  · 点任务栏上的窗口按钮: 聚焦 / 再点一下最小化 (最小化后点它恢复)
  · 文件管理器: 点一下选中, 再点一下打开 (文件夹进入, 文件用记事本打开)
  · 右侧滚动条: 点哪儿跳哪儿

键盘:
  · F3        开始菜单
  · Tab       切换窗口
  · F4        关闭当前窗口
  · F6        最小化当前窗口
  · F7        最大化 / 还原当前窗口
  · F5        重新扫描 /apps (新丢进去的应用不用重启)
  · 移动窗口: 点标题栏拿起 -> 再点目标位置放下 (只需鼠标/触摸)
  · 对话框里: 回车确定, 退格删除, 要取消点 [取消] 按钮
    (Esc 在游戏里会直接退出电脑界面, 不能当取消键用)

文件管理器:
  · 键盘: 上下选 / 回车打开 / Backspace 上一级 / Delete 删除
          F2 改名 / r 刷新 / 鼠标点选同触摸
  · 受保护: /startup.lua 不能改/删; root 可以删 /os (删除前会警告, 删了要重装才能启动)
  · 删除文件夹会连里面所有内容一起删 (有确认框)

记事本:
  · 键盘输入即可编辑 (支持中文)
  · F2 保存, 底部 [保存] [另存]
  · 关闭时若有未保存修改会问你
  · 左下角显示 行/列

终端:
  · 输入命令回车执行, 上下键翻历史命令
  · 输入行编辑: 左右移动光标 / Home End / Delete / Ctrl+A 行首 / Ctrl+E 行尾
    Ctrl+U 清空 / Ctrl+C 取消当前输入 / Ctrl+V 粘贴 (系统剪贴板)
  · Ctrl+C 不能复制: CC 没有写系统剪贴板的接口; 只能粘贴
  · 常用命令: help / ls / cd / pwd / cat / mkdir / touch / rm / mv / cp
    echo (支持 > 和 >> 写到文件) / apps / open <应用> / clear / date / id / exit
  · PageUp/PageDown 翻看输出
  · 右侧有滚动条: 点哪儿跳哪儿 (顶部最旧, 底部最新)
  · 例: echo 你好 > /hello.txt    然后 open notepad /hello.txt
  · /startup.lua 仍然受保护; root 可以用 rm 删 /os (会提示, 删了要重装)

音乐:
  · 播放 /music 目录里的 .dfpwm (可选 /music/names.txt: 文件名=显示名)
  · 键盘: 上下选歌 / 回车播放停止 / 空格停止 / 左右上首下首
          = - 音量 / r 重新扫描
  · 触摸: 点歌名 = 播放/停止; 底部 [上首] [停止] [下首] [音量-] [音量+] [刷新]
  · 最小化或切到别的窗口也会继续播; 关窗口才停止
  · 需要扬声器 (直接贴电脑, 或用有线调制解调器接线缆)
  · mp3 等格式要先转成 .dfpwm (用版本目录下的音乐转换工具)
  · 想换目录: 终端 open music /别的目录

应用接口
--------
看 /apps/_template.lua, 里面有完整说明和范例。
简单说: 在 /apps/ 写一个 xxx.lua 返回 { id, name, icon, width, height,
new(ctx, params) -> { draw(g), action(a), touch(x,y), key(k), char(c),
                       tick(), event(e,p1,p2,p3), close() } },
按 F5 或重启就出现在开始菜单和桌面上。

用户系统
--------
两个用户: root (管理员) 和 user (普通用户)。
开机默认以 user 登录 (以前默认 root); 用 passwd 设了密码之后, 开机/注销
会弹出登录框 (默认选 user; 选 root 要输 root 密码)。
root 没设密码时: su root 和登录框选 root 都会被拒绝; 用 sudo 切到 root 再 passwd root 设置。

root: 所有权限。 user 的限制:
  · 只能修改/新建/删除/改名/保存 /home/user 里面的文件 (文件管理器/记事本/终端都一样)
  · 不能用 reboot / shutdown / allowlua (要用 sudo)
  · 不能把文件写到 /apps (装软件) —— 因为 /apps 不在 home 里
  · 不能运行 .lua 文件 (终端 run/lua 命令), 除非 root 允许

  sudo 密码 = root 密码:
  · 第一次用 sudo 设置的新密码, 同时就是 root 的密码
  · 之后 su root / 登录框选 root 都用这个密码
  · root 用 passwd 改密码也会同步改 sudo 密码
  · 还没设过 sudo/root 密码时, su root 和登录框选 root 都会被拒绝

终端命令:
  whoami            显示当前用户
  su <用户>         切换用户 (su root 必须输 root 密码; 没设密码不能切)
  logout            注销 (重新登录)
  passwd [用户]     设置新密码 (普通用户只能改自己)
  sudo <命令>       以 root 身份执行一次命令
                      第一次用 sudo 会让你设置一个新密码 (输两次),
                      这个密码同时就是 root 的密码; 之后每次用 sudo 都要输入
  sudo              (不带命令) 直接切换成 root 身份
  allowlua on|off   root 开关: 是否允许普通用户运行 .lua 文件
  run <文件.lua>    运行一个脚本 (脚本里的 print 会显示在终端)
  reboot/shutdown   只有 root 或 sudo 能用

  · sudo 后的命令同样受 .lua 开关等规则约束 (sudo 只是临时变成 root)
  · 密码只存哈希, 不存明文 (简单的哈希, 不是加密, 别当真实安全用)
  · /startup.lua 任何人(包括 root) 在文件管理器里都不能改删; root 可以删除 /os

配置
----
/os/config.txt:
  lang=zh            界面语言
  monitor=auto       用哪块显示屏 (auto 自动找)
  scale=auto         字号 (auto / 0.5 / 1 / 1.5 ...)

改完 reboot 生效。

已知限制
--------
· 界面是中文, 没装 CC UTF-8 Compat 会乱码/问号
· 显示器触摸没有拖动事件, 所以窗口是"点标题拿起 -> 点位置放下"
· 小屏 (1x1 显示器) 能跑但窗口会比较挤
