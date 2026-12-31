# 🖥️ LomsOS v1.2.1 🖥️

在 CC: Tweaked 电脑上跑的图形桌面操作系统 —— 多窗口、文件管理、记事本、终端、用户权限，全都有。

*[English](README.en.md) · **中文***

![LomsOS 桌面](docs/files.png)

## 截图

| 文件管理器 | 终端 |
|---|---|
| ![文件管理器](docs/files.png) | ![终端](docs/terminal-help.png) |
| **关于** | **终端 ls** |
| ![关于](docs/about.png) | ![终端 ls](docs/terminal-ls.png) |

```
[i]            ┌──────────────────────────────────────┐
  关于         │ 文件 /                          [-][+][x] │
               ├──────────────────────────────────────┤
[F]            │  /                                   │
  文件         │ D apps                               │
               │ D home                               │
[E]            │ D os                                 │
  记事本       │   startup.lua                49B     │
               │   README.txt                 5.7K    │
[T]            │ [root] 共 5 项 · apps/               │
  终端         │ [上] [新文件夹] [新文件] [改名] [删除] │
               └──────────────────────────────────────┘
[菜单]  文件 /   终端                                  12:34
```

## 如何下载？

  1. 点击 **Releases**，下载 `LomsOS-v1.2.1.zip`
  2. 解压后把里面的东西全部放进电脑目录
     `saves/<世界名>/computercraft/computer/<电脑ID>/`

也可以手动复制仓库里的 `startup.lua`、`os/`、`apps/`，效果一样。

## 如何安装？

  1. 确保游戏里装了 **CC: Tweaked 1.100 或更高**（测试版本 1.121）
  2. **必须**装 [**CC UTF-8 Compat**](https://github.com/Kondrashka177/CC-UTF8-Compat)
     —— 界面是中文的，没它中文全是问号
  3. 把文件放进电脑目录（见上）
  4. 游戏里对电脑输入 `reboot`，或者重新进世界

推荐接一块**高级显示屏**（可以手点）；没有屏也能在电脑自己的屏幕上用，
只是窗口会挤一点。

## 一键安装（空电脑）

不想拷文件？在游戏里的空电脑终端输入这一行（需要电脑能访问外网，单机默认开 HTTP）：

```
wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.2.1/install.lua
```

`raw.githubusercontent.com` 不通就用镜像：

```
wget run https://cdn.jsdelivr.net/gh/737max6/LomsOS@v1.2.1/install.lua
```

安装器会自动建好 `os/`、`apps/`、`startup.lua`、`README.txt`，装完输入 `reboot` 就能进桌面。
（已有的 `startup.lua` 会先备份成 `startup.lua.bak`。）

> 链接里的 `v1.2.1` 是固定版本号，别改回 `@main` —— jsDelivr 对 `@main` 有缓存，
> 可能下到旧文件（装完还是旧版本）。

## 开机是什么样？

启动时先显示启动画面，然后：

  * **有用户设了密码** → 弹出登录框，默认选 `user`；要 root 就点/切到 `root` 再输密码
  * **没设密码**（第一次启动）→ 直接以 **user** 进入（想用 root：终端输入 `sudo`）

## 如何操作？

**窗口**

  * 标题栏右边三个按钮：`[-]` 最小化、`[+]` 最大化（再点还原）、`[x]` 关闭
  * 点标题栏**拿起**窗口（整窗变橙色，标题变成 `移动: ...`），再点目标位置**放下**
    （电脑自带终端里用鼠标可以直接拖）
  * 点任务栏上的窗口按钮：聚焦 / 再点一下最小化

**键位**

  * `F3` 开始菜单、`Tab` 切换窗口、`F4` 关闭窗口
  * `F6` 最小化、`F7` 最大化/还原、`F5` 重新扫描应用
  * 记事本里 `F2` 保存

**触摸屏**

  * 点桌面图标或底部 `[菜单]` 打开应用
  * 开始菜单最下面有 `关机` 和 `重启`（会先确认）

## 有哪些应用？

| 应用 | 做什么 |
|---|---|
| **文件** | 浏览目录、打开文件、新建文件夹/文件、改名、删除（带确认；`/startup.lua` 受保护；root 可以删除 `/os`，有警告）、右侧滚动条 |
| **记事本** | 编辑文本、保存/另存、中文输入、行列号、关闭前提醒未保存 |
| **终端** | 命令行，见下面；输出有滚动条，上下键翻历史命令 |
| **音乐** | 播放 `/music` 里的 `.dfpwm`；选歌 / 上首下首 / 停止 / 音量，后台也继续播 |
| **关于** | 版本和快捷键 |

在 `/apps/` 里放一个 `xxx.lua` 就是新应用（照 `apps/_template.lua` 写），
按 `F5` 就能在菜单里看到，不用重启。

**音乐播放器**

  * 播放 `/music` 里的 `.dfpwm`（可选 `/music/names.txt` 写显示名，格式 `文件名=显示名`）
  * 键盘：`↑↓` 选歌、`回车` 播放/停止、`空格` 停止、`←→` 上一首/下一首、`=` `-` 音量、`r` 重新扫描
  * 触摸：点歌名播放/停止，底部 `[上首] [停止] [下首] [音量-] [音量+] [刷新]`
  * 窗口**最小化或切到别的窗口时继续播放**，关窗口才停止
  * 需要扬声器（贴着电脑，或用有线调制解调器接到线缆上都行）
  * mp3 / ogg 等要先转成 `.dfpwm` 再放进去（用你之前的音乐转换工具）
  * 默认读 `/music`；也可以 `open music /其他目录` 换目录
  * 音乐播放器也有单独仓库：[LomsOS-Music](https://github.com/737max6/LomsOS-Music)

## 用户系统

账户分 **root**（超级管理员）和 **user**（普通用户）。

| 操作 | root | user |
|---|---|---|
| 修改 / 新建 / 删除 / 保存文件 | 全部 | 只能改 `/home/user` 里面 |
| 往 `/apps` 装软件 | ✅ | ❌ |
| 运行 `.lua` 文件 | ✅ | ❌（root 可以 `allowlua on` 开放） |
| `reboot` / `shutdown` / `allowlua` | ✅ | 需要 `sudo` |

**root 可以删除 `/os` 文件夹**（文件管理器里选中 `os` 点删除，或终端 `rm /os`）：
删除前会弹警告，删掉后 LomsOS 无法启动，需要重新运行安装器；普通用户仍然不能动 `/os`，
`/startup.lua` 仍受保护。

**开机默认以 `user` 登录。** root 没设密码时，`su root` 和登录框里选 root 都会被拒绝；
先用 `sudo` 切到 root（第一次会设 sudo 密码），再 `passwd root` 给 root 设个密码就行。

**sudo 密码 = root 密码。** 第一次用 `sudo` 设置新密码时，root 的密码也会一起设成同一个；
之后 `su root` / 登录框选 root 都用这个密码。反过来用 `passwd root` 改密码也会同步改 sudo 密码。

常用命令：

```
whoami              当前用户
su user             切换用户（有密码会要输；su root 必须输 root 密码）
logout              注销，回登录框
passwd              设/改密码（root 也能 passwd user）
sudo <命令>         以 root 身份执行一次
                     第一次用会先让你设置一个新密码
sudo                （不带命令）切换成 root 身份
allowlua on|off     root 开关：普通用户能否运行 .lua
run <文件.lua>      运行脚本
```

## 终端命令一览

| 命令 | 说明 |
|---|---|
| `ls` / `cd` / `pwd` | 列目录、切换目录、显示当前目录 |
| `cat` | 查看文件（最多显示 200 行） |
| `mkdir` / `touch` / `rm` / `mv` / `cp` | 新建目录、建空文件、删除、移动、复制 |
| `echo 文字 > 文件` / `>>` | 写入 / 追加到文件 |
| `apps` / `open <应用> [参数]` | 列应用 / 打开应用 |
| `run <文件.lua>` / `lua <文件.lua>` | 运行脚本 |
| `clear` / `date` / `id` / `help` / `exit` | 清屏、时间、电脑信息、帮助、关终端 |
| `reboot` / `shutdown` | 重启 / 关机（仅 root） |

**终端输入行**：`←→` 移动光标、`Home`/`End`、`Delete`、`Ctrl+A` 行首、`Ctrl+E` 行尾、`Ctrl+U` 清空、
`Ctrl+C` 取消当前输入、`Ctrl+V` 粘贴（系统剪贴板，对话框输入框里也能粘）。

> CC: Tweaked 没有「写系统剪贴板」的接口，所以只能粘贴，不能把终端里的字复制到游戏外 ——
> `Ctrl+C` 在终端里是取消当前输入（不是复制）。

## 配置

打开 `/os/config.txt`（改完 `reboot` 生效）：

```
lang=zh            界面语言
monitor=auto       用哪块显示屏（auto 自动找；也可以写 monitor_3 / top）
scale=auto         字号（auto / 0.5 / 1 / 1.5 ...）
```

系统数据：

  * `/os/users.dat` —— 用户密码哈希、sudo 密码、`allowlua` 开关（自动生成）
  * `/home/user/` —— 普通用户的家目录

## 常见问题

**Q：中文显示成问号 / 乱码？**

没装 **CC UTF-8 Compat**。装上再 `reboot`。

**Q：窗口拖不动？**

显示器触摸没有拖动事件：要**点一下标题栏拿起**，再**点一下目标位置放下**。
在电脑自带终端上用鼠标可以直接拖。

**Q：把密码忘了？**

在电脑外把 `os/users.dat` 删掉，`reboot` 就会恢复成无密码、默认以 `user` 自动登录。

**Q：普通用户不能运行 .lua？**

用 root（或 `sudo allowlua on`）在终端里输入 `allowlua on` 即可。

**Q：怎么回 CraftOS 命令行？**

按 `Ctrl+T`，再输入 `/os/main.lua` 回车可重新进入桌面。

**Q：密码安全吗？**

密码只存简单哈希，不是真加密 —— 这是游戏里的系统，别拿来放真密码。

## 文件结构

```
saves/<世界>/computercraft/computer/<ID>/
├─ startup.lua
├─ README.txt
├─ os/
│  ├─ ui.lua        文字排版 + 帧缓冲 + 绘制工具
│  ├─ wm.lua        窗口管理 / 任务栏 / 开始菜单 / 对话框
│  ├─ apps.lua      应用注册表（扫描 /apps）
│  ├─ auth.lua      用户系统（root / user / sudo）
│  ├─ main.lua      启动与主循环
│  └─ config.txt    配置
└─ apps/
   ├─ files.lua     文件管理器
   ├─ notepad.lua   记事本
   ├─ terminal.lua  终端
   ├─ music.lua     音乐播放器
   ├─ about.lua     关于
   └─ _template.lua 写应用用的模板和接口说明
```

## 致谢

  * [CC: Tweaked](https://github.com/cc-tweaked/CC-Tweaked)：终端 / 显示屏 API
  * [CC UTF-8 Compat](https://github.com/Kondrashka177/CC-UTF8-Compat)：中文显示

## 许可证

本项目是 **MIT**（见 `LICENSE`）。

## AI使用

脚本由Deepseek编写

