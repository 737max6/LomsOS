# 🖥️ LomsOS v1.2.1 🖥️

A graphical desktop OS for **CC: Tweaked** computers — multi-window, file manager, notepad, terminal and a user/permission system.

*[中文](README.md) · **English***

![LomsOS desktop](docs/files.png)

## Screenshots

| File manager | Terminal |
|---|---|
| ![File manager](docs/files.png) | ![Terminal](docs/terminal-help.png) |
| **About** | **Terminal ls** |
| ![About](docs/about.png) | ![Terminal ls](docs/terminal-ls.png) |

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

## How do I download?

  1. Click **Releases** on the right and grab `LomsOS-v1.2.1.zip`
  2. Unzip everything into your computer's folder:
     `saves/<world>/computercraft/computer/<id>/`

Or copy `startup.lua`, `os/` and `apps/` from the repository by hand.

## How do I install?

  1. Make sure **CC: Tweaked 1.100 or newer** is installed (tested on 1.121)
  2. **Required:** [**CC UTF-8 Compat**](https://github.com/Kondrashka177/CC-UTF8-Compat)
     — the UI is Chinese, without it Chinese turns into `?`
  3. Put the files in the computer folder (see above)
  4. Run `reboot` on the computer in-game, or rejoin the world

An **advanced monitor** (touch) is recommended; the computer's own terminal works too,
just a bit cramped.

## One-command install (blank computer)

In an empty computer's terminal, type:

```
wget run https://raw.githubusercontent.com/737max6/LomsOS/v1.2.1/install.lua
```

If `raw.githubusercontent.com` is blocked, use the mirror:

```
wget run https://cdn.jsdelivr.net/gh/737max6/LomsOS@v1.2.1/install.lua
```

The installer creates `os/`, `apps/`, `startup.lua` and `README.txt`; then type `reboot`.
(An existing `startup.lua` is backed up to `startup.lua.bak` first.)

> Keep the `v1.2.1` tag in the URL instead of `@main`: jsDelivr caches branches and
> may serve stale (old-version) files.

## What happens on boot?

A splash screen shows first, then:

  * **If a user has a password** → a login dialog appears, `user` selected by default; pick `root` or `user`, then type the password
  * **No passwords set** (first boot) → you are logged in as **user** directly (to get root, type `sudo`)

## How do I use it?

**Windows**

  * Title bar buttons: `[-]` minimize, `[+]` maximize (click again to restore), `[x]` close
  * Click the title bar to **pick up** a window (the whole frame turns orange, title becomes
    `移动: ...`), then click where you want it.
    (on the computer's own terminal you can drag with the mouse directly)
  * Click a taskbar button: focus / click again to minimize

**Keyboard**

  * `F3` start menu, `Tab` switch windows, `F4` close window
  * `F6` minimize, `F7` maximize/restore, `F5` rescan apps
  * `F2` save in Notepad

**Touch screen**

  * Tap a desktop icon or `[菜单]` at the bottom to open an app
  * The bottom of the start menu has `关机` (shutdown) and `重启` (reboot), both ask first

## Which apps are included?

| App | What it does |
|---|---|
| **文件 (Files)** | Browse, open, create folders/files, rename, delete (with confirm; `/startup.lua` protected; root can delete `/os` with a warning), scrollbar |
| **记事本 (Notepad)** | Edit text, save / save as, Chinese input, line/column, warns about unsaved changes |
| **终端 (Terminal)** | Command line (see below), scrollbar, Up/Down command history |
| **音乐 (Music)** | Plays `.dfpwm` files in `/music`; pick songs, prev/next, stop, volume; keeps playing in background |
| **关于 (About)** | Version and shortcuts |

Drop an `xxx.lua` into `/apps/` and it becomes a new app (copy `apps/_template.lua`),
press `F5` and it shows up in the menu — no reboot needed.

**Music player**

  * Plays `.dfpwm` files in `/music` (optional `/music/names.txt` maps `filename=display name`)
  * Keyboard: `↑↓` select, `Enter` play/stop, `Space` stop, `←→` prev/next, `=` `-` volume, `r` rescan
  * Touch: tap a song to play/stop; bottom buttons `[上首] [停止] [下首] [音量-] [音量+] [刷新]`
  * Keeps playing when **minimized or in the background**; stops when the window is closed
  * Needs a speaker (attached directly, or reachable through a wired modem)
  * Convert mp3 / ogg etc. to `.dfpwm` first with the converter tool
  * Reads `/music` by default; `open music /other/dir` opens another folder
  * The music player also has its own repo: [LomsOS-Music](https://github.com/737max6/LomsOS-Music)

## User system

Two accounts: **root** (admin) and **user** (regular).

| Operation | root | user |
|---|---|---|
| Modify / create / delete / save files | everything | only inside `/home/user` |
| Write to `/apps` (install software) | ✅ | ❌ |
| Run `.lua` files | ✅ | ❌ (root can `allowlua on` to allow) |
| `reboot` / `shutdown` / `allowlua` | ✅ | needs `sudo` |

**Root can delete the `/os` folder** (select `os` in Files and delete, or `rm /os` in the terminal):
a warning is shown first; once `/os` is gone LomsOS cannot boot and the installer must be run again.
Regular users still cannot touch `/os`, and `/startup.lua` remains protected.

**The system boots as `user` by default.** While root has no password, `su root` and choosing
root in the login dialog are both refused; use `sudo` to become root (the first time sets a
sudo password), then `passwd root` to give root a password.

**The sudo password is the root password.** The first time `sudo` asks you to set a new
password, root's password is set to the same one, so `su root` and root login use it too.
Changing it with `passwd root` also updates the sudo password.

Useful commands:

```
whoami              who am I
su user             switch user (asks password if set; su root always needs the root password)
logout              log out, back to the login dialog
passwd              set / change password (root can also do passwd user)
sudo <command>      run one command as root
                     the first time you use it, it asks you to set a new password
sudo                (no command) switch to root permanently
allowlua on|off     root-only: allow regular users to run .lua files
run <file.lua>      run a script
```

## Terminal commands

| Command | What it does |
|---|---|
| `ls` / `cd` / `pwd` | list, change dir, print working dir |
| `cat` | show a file (first 200 lines) |
| `mkdir` / `touch` / `rm` / `mv` / `cp` | make dir, touch file, delete, move, copy |
| `echo text > file` / `>>` | write / append to a file |
| `apps` / `open <app> [arg]` | list apps / open an app |
| `run <file.lua>` / `lua <file.lua>` | run a script |
| `clear` / `date` / `id` / `help` / `exit` | clear, date, computer info, help, close terminal |
| `reboot` / `shutdown` | reboot / shut down (root only) |

**Terminal input line**: `←→` move cursor, `Home`/`End`, `Delete`, `Ctrl+A` start of line,
`Ctrl+E` end of line, `Ctrl+U` clear, `Ctrl+C` cancel current input, `Ctrl+V` paste
(system clipboard; also works in dialog input boxes).

> CC: Tweaked has no API to write the system clipboard, so you can paste but cannot copy
> from the terminal to outside the game — `Ctrl+C` in the terminal cancels the current input.

## Configuration

Edit `/os/config.txt` (takes effect after `reboot`):

```
lang=zh            UI language
monitor=auto       which monitor to use (auto = first found; or e.g. monitor_3 / top)
scale=auto         text scale (auto / 0.5 / 1 / 1.5 ...)
```

System data:

  * `/os/users.dat` — password hashes, sudo password, `allowlua` flag (created automatically)
  * `/home/user/` — regular user's home folder

## FAQ

**Q: Chinese is showing as `?`?**

Install **CC UTF-8 Compat**, then `reboot`.

**Q: I can't drag windows?**

Monitors have no drag events: **click the title bar to pick up**, then **click where you want it**.
With a mouse on the computer's own terminal you can drag directly.

**Q: I forgot the password?**

Delete `os/users.dat` on your PC, then `reboot` — it goes back to no password, auto `user` login.

**Q: A regular user can't run .lua files?**

As root (or with `sudo allowlua on`) type `allowlua on` in the terminal.

**Q: How do I get back to the CraftOS shell?**

Press `Ctrl+T`; type `/os/main.lua` and Enter to start the desktop again.

**Q: Are passwords secure?**

Passwords are stored as a simple hash, not real encryption — this is an in-game system,
don't put real passwords in it.

## File layout

```
saves/<world>/computercraft/computer/<ID>/
├─ startup.lua
├─ README.txt
├─ os/
│  ├─ ui.lua        text layout + framebuffer + drawing helpers
│  ├─ wm.lua        window manager / taskbar / start menu / dialogs
│  ├─ apps.lua      app registry (scans /apps)
│  ├─ auth.lua      user system (root / user / sudo)
│  ├─ main.lua      boot and main loop
│  └─ config.txt    configuration
└─ apps/
   ├─ files.lua     file manager
   ├─ notepad.lua   notepad
   ├─ terminal.lua  terminal
   ├─ music.lua     music player
   ├─ about.lua     about
   └─ _template.lua app template and API notes
```

## Credits

  * [CC: Tweaked](https://github.com/cc-tweaked/CC-Tweaked): terminal / monitor APIs
  * [CC UTF-8 Compat](https://github.com/Kondrashka177/CC-UTF8-Compat): Chinese text rendering

## License

**MIT** (see `LICENSE`).

## AI

Script written by DeepSeek.
