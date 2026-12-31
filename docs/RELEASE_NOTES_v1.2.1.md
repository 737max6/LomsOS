# 🖥️ LomsOS v1.2.1

## 这个版本有什么

  * **root 现在可以在系统里删除 `/os` 文件夹**
    * 文件管理器：选中 `os` → `[删除]`，会先弹出警告
    * 终端：`rm /os`（支持递归删除目录）
    * 删掉后 LomsOS 无法启动，需要重新运行安装器；`/startup.lua` 仍然受保护
    * 普通用户（user）仍然不能删 `/os`
  * 安装器提示全部改成英文（`install.lua`），方便非中文用户
  * 版本号更新为 v1.2.1

## 从 v1.2.0 升级

  * 下载 `LomsOS-v1.2.1.zip` 解压覆盖到电脑目录（`os/users.dat` 和 `/home` 不会被覆盖）
  * 或者重跑一键安装器（同样不会动 `users.dat` 和 `/home`）：
    ```
    wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.2.1/install.lua
    ```
  * 装完 `reboot`
  * ⚠️ 请用带 `v1.2.1` 的固定版本链接，不要用 `@main`：jsDelivr 对 `@main` 有缓存，
    可能下到旧文件

## 下载哪个？

  * `LomsOS-v1.2.1.zip` —— 整个系统，解压到电脑的存档目录
    `saves/<世界名>/computercraft/computer/<电脑ID>/` 就能用

## 装之前

  1. **CC: Tweaked 1.100 或更高**（测试版本 1.121）
  2. **必须**装 [CC UTF-8 Compat](https://github.com/Kondrashka177/CC-UTF8-Compat)，
     不然中文全是问号
  3. 推荐高级显示屏（可以手点）；没有也能用电脑自带终端

# 本程序绝对没有木马/病毒！
