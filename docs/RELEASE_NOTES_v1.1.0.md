# 🖥️ LomsOS v1.1

紧急更新版：修复两个用户系统漏洞 + 默认用户调整。

## 修了什么

  * **开机默认用户从 `root` 改成 `user`**（第一次启动没密码时也是直接进 `user`；
    有密码时登录框默认选 `user`）
  * **`su root` 不再能无密码切换**：root 设了密码就输密码，没设密码就直接拒绝
  * **root 没设密码时，登录框里也选不进 root**（提示用 `sudo` 切换）
  * **`sudo` 不带命令 = 切换到 root**（以前只提示用法）
  * **sudo 密码 = root 密码**：第一次用 `sudo` 设置的新密码，同时就是 root 的密码；
    之后 `su root`、登录框选 root 都用这个密码；`passwd root` 改密码也会同步改 sudo
  * `sudo` 第一次仍然会让你设置新密码，之后每次都要输
  * 保留 v1.0 修过的：`su` 对没设密码的 root 的处理

## 怎么用

开机直接进 `user`。想用 root：

```
user:/> sudo          ← 第一次设置新密码（同时就是 root 密码），之后输入密码，直接切到 root
root:/> passwd root   ← 想改密码时用，会同时改 root 和 sudo（可选）
```

想切回普通用户：

```
root:/> su user
```

## 从 v1.0 升级

  * 下载 `LomsOS-v1.1.zip` 解压覆盖到电脑目录（`os/users.dat` 和 `/home` 不会被覆盖）
  * 或者重跑一键安装器（同样不会动 `users.dat` 和 `/home`）：
    ```
    wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.1.0/install.lua
    ```
  * 装完 `reboot`
  * ⚠️ 请用上面带 `v1.1.0` 的固定版本链接，不要用 `@main`：jsDelivr 对 `@main` 有缓存，
    可能下到 v1.0 的旧文件
  * 之前已经用 `sudo` 设过密码的电脑：那个 `sudo` 密码会直接当成 root 密码用，
    不用重新设置；`su root` 直接输它就行

## 下载哪个？

  * `LomsOS-v1.1.zip` —— 整个系统，解压到电脑的存档目录
    `saves/<世界名>/computercraft/computer/<电脑ID>/` 就能用

## 装之前

  1. **CC: Tweaked 1.100 或更高**
  2. **必须**装 [CC UTF-8 Compat](https://github.com/Kondrashka177/CC-UTF8-Compat)，
     不然中文全是问号
  3. 推荐高级显示屏（可以手点）；没有也能用电脑自带终端

# 本程序绝对没有木马/病毒！
