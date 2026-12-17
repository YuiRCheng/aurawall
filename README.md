**English** | [简体中文](#简体中文)

# AuraWall

A tiny zero-dependency Windows tool that switches and rotates your desktop wallpaper based on the system light/dark theme. Built with the built-in Windows PowerShell 5.1 + WinForms — no runtime to install, no admin rights required.

![screenshot](docs/screenshot-en.png)

## Features

- **Follows the system theme**: reads `HKCU\...\Themes\Personalize` — light wallpapers in light mode, dark wallpapers in dark mode
- **Automatic rotation**: rotates through dark wallpapers at a set interval in dark mode (default 30 minutes); optional rotation in light mode too
- **Tray icon**: left-click = next wallpaper; right-click menu = next wallpaper / open wallpaper console / pause auto-rotation / open wallpaper folder / exit
- **Wallpaper console**: current wallpaper preview, light/dark source folders, rotation interval, pause / apply now / restart background, live log; supports follow-system / light / dark UI and English/Chinese
- **Desktop context menu**: right-click on the desktop → "Next wallpaper"
- **Command line**: `wallpaper-mode-sync.ps1 -Next` (next wallpaper), `-Once` (sync once), `-ApplyNow` (re-apply for the current mode and reset the timer)

## Requirements

- Windows 10 / 11
- Windows PowerShell 5.1 (built into Windows, nothing to install)
- No admin rights needed (only writes per-user `HKCU` registry keys)

## Installation

1. Download or clone this repository to any folder, e.g. `D:\Tools\aurawall`
2. Put your wallpaper images into the `dark\` and `light\` folders (supports `jpg` / `jpeg` / `png` / `bmp`, rotated in filename order; you can point to other folders later from the console)
   - Files in the light folder whose names start with `light-` are ignored (handy for spare images)
3. Open PowerShell in the repository folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` does four things (all per-user):

- Registers startup: `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` → `AuraWall`
- Adds the desktop context-menu item "Next wallpaper"
- Creates an "AuraWall" Start-menu shortcut (opens the console)
- Starts the background watcher right away

Afterwards, at any time:

- Search **AuraWall** in the Start menu to open the console (or double-click `gui\console.vbs`)
- Right-click the desktop → "Next wallpaper", or click the tray icon

### Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

Removes the startup entry, context-menu item and Start-menu shortcut and stops the background process; `dark\`, `light\`, `config.json` and logs are kept.

## Configuration

The console saves settings to `config.json` in the repository root (defaults are used when absent):

| Field | Default | Description |
|---|---|---|
| `DarkDir` | `<app dir>\dark` | Dark-mode wallpaper folder |
| `LightDir` | `<app dir>\light` | Light-mode wallpaper folder |
| `IntervalMinutes` | `30` | Rotation interval in minutes (minimum 1) |
| `LightRotate` | `false` | Whether to auto-rotate in light mode too |
| `UiTheme` | `auto` | Console theme: `auto` / `light` / `dark` |
| `UiLang` | `zh` | Console language: `zh` / `en` |

Runtime state goes to `state.json` and logs to `sync.log` (both are git-ignored).

## How it works

- `wallpaper-mode-sync.ps1` stays in the background (single-instance mutex `Local\WallpaperModeSync`), checks the system light/dark mode every 2 seconds, sets the wallpaper via `SystemParametersInfo(SPI_SETDESKWALLPAPER)` (stretched fill), and provides the tray icon.
- `gui\wallpaper-console.ps1` is the WinForms console; it only reads/writes the config and state files and passes commands to the background process (`-Next` / `-ApplyNow`) — it does not stay resident itself.
- `gui\ui-kit.cs` holds the custom controls used by the console (rounded cards, pill labels, flat buttons).

```
aurawall/
├─ wallpaper-mode-sync.ps1    # background watcher + tray
├─ start-wallpaper-sync.vbs   # launch the watcher without a window
├─ next-wallpaper.vbs         # windowless "next wallpaper" entry (called by the context menu)
├─ install.ps1                # install / uninstall script
├─ wallpaper.ico              # context-menu icon
├─ gui/
│  ├─ wallpaper-console.ps1   # wallpaper console
│  ├─ console.vbs             # open the console without a window
│  ├─ ui-kit.cs               # custom controls
│  ├─ console.ico
│  └─ icons/                  # UI icons
├─ dark/                      # dark wallpapers (images not tracked)
└─ light/                     # light wallpapers (images not tracked)
```

## Notes

- The repo ships no wallpaper images — supply your own in `dark\` / `light\`.
- The two `.ps1` files contain Chinese text and must be saved as **UTF-8 with BOM** (a Windows PowerShell 5.1 requirement); keep that in mind when editing.
- Windows desktop only; only touches the current user's wallpaper and `HKCU` registry keys.

## License

[MIT](LICENSE)

---

## 简体中文

# AuraWall（昼夜壁纸）

小巧的零依赖 Windows 工具：跟随系统浅色/深色模式自动切换并轮换桌面壁纸。使用 Windows 自带的 PowerShell 5.1 + WinForms 构建——无需安装运行时，无需管理员权限。

![screenshot](docs/screenshot.png)

## 功能

- **跟随系统主题**：读取 `HKCU\...\Themes\Personalize` —— 浅色模式用浅色壁纸、深色模式用深色壁纸
- **自动轮换**：深色模式下按设定间隔轮换深色壁纸（默认 30 分钟）；浅色模式也可选择轮换
- **托盘图标**：左键 = 下一张壁纸；右键菜单 = 下一张壁纸 / 打开壁纸控制台 / 暂停自动轮换 / 打开壁纸目录 / 退出
- **壁纸控制台**：当前壁纸预览、浅/深色源目录、轮换间隔、暂停 / 立即应用 / 重启后台、实时日志；支持跟随系统 / 浅色 / 深色界面和中/英文
- **桌面右键菜单**：桌面右键 →「下一张壁纸」
- **命令行**：`wallpaper-mode-sync.ps1 -Next`（下一张）、`-Once`（同步一次）、`-ApplyNow`（按当前模式重新应用并重置定时器）

## 环境要求

- Windows 10 / 11
- Windows PowerShell 5.1（系统自带，无需安装）
- 无需管理员权限（只写当前用户的 `HKCU` 注册表项）

## 安装

1. 下载或克隆本仓库到任意目录，例如 `D:\Tools\aurawall`
2. 把你的壁纸图片放进 `dark\` 和 `light\` 文件夹（支持 `jpg` / `jpeg` / `png` / `bmp`，按文件名顺序轮换；之后可在控制台改到别的目录）
   - light 文件夹中文件名以 `light-` 开头的图片会被忽略（方便放备用图）
3. 在仓库目录打开 PowerShell 并运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` 做四件事（全部只影响当前用户）：

- 注册开机自启：`HKCU\Software\Microsoft\Windows\CurrentVersion\Run` → `AuraWall`
- 添加桌面右键菜单项「下一张壁纸」
- 创建开始菜单快捷方式「AuraWall」（打开控制台）
- 立即启动后台监听进程

之后随时可以：

- 在开始菜单搜索 **AuraWall** 打开控制台（或双击 `gui\console.vbs`）
- 桌面右键 →「下一张壁纸」，或点击托盘图标

### 卸载

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

移除开机自启、右键菜单和开始菜单快捷方式并停止后台进程；`dark\`、`light\`、`config.json` 和日志会保留。

## 配置

控制台把设置保存到仓库根目录的 `config.json`（缺省时使用默认值）：

| 字段 | 默认值 | 说明 |
|---|---|---|
| `DarkDir` | `<程序目录>\dark` | 深色模式壁纸目录 |
| `LightDir` | `<程序目录>\light` | 浅色模式壁纸目录 |
| `IntervalMinutes` | `30` | 轮换间隔（分钟，最小 1） |
| `LightRotate` | `false` | 浅色模式是否也自动轮换 |
| `UiTheme` | `auto` | 控制台主题：`auto` / `light` / `dark` |
| `UiLang` | `zh` | 控制台语言：`zh` / `en` |

运行状态写入 `state.json`，日志写入 `sync.log`（两者都已 gitignore）。

## 工作原理

- `wallpaper-mode-sync.ps1` 常驻后台（单实例互斥量 `Local\WallpaperModeSync`），每 2 秒检查一次系统明暗模式，通过 `SystemParametersInfo(SPI_SETDESKWALLPAPER)`（拉伸填充）设置壁纸，并提供托盘图标。
- `gui\wallpaper-console.ps1` 是 WinForms 控制台；它只读写配置/状态文件并向后台进程发命令（`-Next` / `-ApplyNow`）——自身不常驻。
- `gui\ui-kit.cs` 存放控制台用到的自定义控件（圆角卡片、胶囊标签、扁平按钮）。

```
aurawall/
├─ wallpaper-mode-sync.ps1    # 后台监听 + 托盘
├─ start-wallpaper-sync.vbs   # 无窗口启动监听
├─ next-wallpaper.vbs         # 无窗口的「下一张壁纸」入口（右键菜单调用）
├─ install.ps1                # 安装 / 卸载脚本
├─ wallpaper.ico              # 右键菜单图标
├─ gui/
│  ├─ wallpaper-console.ps1   # 壁纸控制台
│  ├─ console.vbs             # 无窗口打开控制台
│  ├─ ui-kit.cs               # 自定义控件
│  ├─ console.ico
│  └─ icons/                  # 界面图标
├─ dark/                      # 深色壁纸（图片不入库）
└─ light/                     # 浅色壁纸（图片不入库）
```

## 备注

- 仓库不附带壁纸图片——请在 `dark\` / `light\` 里放你自己的图。
- 两个 `.ps1` 文件包含中文，必须保存为 **UTF-8 with BOM**（Windows PowerShell 5.1 的要求）；修改时请注意。
- 仅支持 Windows 桌面；只改当前用户的壁纸与 `HKCU` 注册表。

## 许可证

[MIT](LICENSE)
