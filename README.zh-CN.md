[English](README.md) | 简体中文

# 昼夜壁纸 · AuraWall

跟随 Windows 亮/暗模式自动切换并轮换桌面壁纸的一个小工具 —— 纯 PowerShell + WinForms，**零依赖**，不需要安装任何运行时、不需要管理员权限。

A tiny zero-dependency Windows tool that switches and rotates your desktop wallpaper based on the system light/dark theme. Built with the built-in Windows PowerShell 5.1 + WinForms.

![screenshot](docs/screenshot.png)

## 功能

- **跟随系统主题**：读取 `HKCU\...\Themes\Personalize`，亮色模式用亮色壁纸，暗色模式用暗色壁纸
- **自动轮换**：暗色模式下按设定间隔在暗色壁纸里轮换（默认 30 分钟）；亮色模式可选是否也轮换
- **托盘常驻**：左键单击 = 换下一张；右键菜单 = 换下一张 / 打开壁纸控制台 / 暂停自动轮换 / 打开壁纸文件夹 / 退出托盘
- **壁纸控制台**：当前壁纸预览、亮暗源目录选择、轮换间隔、暂停/立即应用/重启后台、实时运行日志；支持深/浅色主题与中/英双语
- **桌面右键菜单**：桌面空白处右键 →「换下一张壁纸」
- **命令行**：`wallpaper-mode-sync.ps1 -Next`（换下一张）、`-Once`（立即同步一次）、`-ApplyNow`（按当前模式重贴并重置计时）

## 运行要求

- Windows 10 / 11
- Windows PowerShell 5.1（系统自带，无需额外安装）
- 无需管理员权限（只写当前用户的 `HKCU` 注册表项）

## 安装

1. 下载或克隆本仓库到任意目录，例如 `D:\Tools\aurawall`
2. 把壁纸图片放进 `dark\` 和 `light\` 两个文件夹（支持 `jpg` / `jpeg` / `png` / `bmp`，按文件名排序轮换；也可以稍后在控制台里改到别的目录）
   - 亮色目录里以 `light-` 开头的文件会被忽略（方便放备用图）
3. 在仓库目录打开 PowerShell 运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` 会做四件事（全部为当前用户级别）：

- 注册开机自启：`HKCU\Software\Microsoft\Windows\CurrentVersion\Run` → `AuraWall`
- 添加桌面右键菜单项「换下一张壁纸」
- 在开始菜单创建「AuraWall」快捷方式（打开控制台）
- 立即启动后台监听

之后随时可以：

- 开始菜单搜索 **AuraWall** 打开控制台（或双击 `gui\console.vbs`）
- 右键桌面空白处 →「换下一张壁纸」，或单击托盘图标

### 卸载

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

只移除开机自启、右键菜单、开始菜单快捷方式并停止后台进程；`dark\`、`light\`、`config.json`、日志等文件都会保留。

## 配置

控制台会把设置保存到仓库根目录的 `config.json`（不存在时使用默认值）：

| 字段 | 默认值 | 说明 |
|---|---|---|
| `DarkDir` | `<程序目录>\dark` | 暗色壁纸文件夹 |
| `LightDir` | `<程序目录>\light` | 亮色壁纸文件夹 |
| `IntervalMinutes` | `30` | 轮换间隔（分钟，最小 1） |
| `LightRotate` | `false` | 亮色模式下是否也自动轮换 |
| `UiTheme` | `auto` | 控制台主题：`auto` / `light` / `dark` |
| `UiLang` | `zh` | 控制台语言：`zh` / `en` |

运行状态写在 `state.json`，日志写在 `sync.log`（两者已加入 `.gitignore`）。

## 工作方式

- `wallpaper-mode-sync.ps1` 常驻后台（单实例互斥锁 `Local\WallpaperModeSync`），每 2 秒检查一次系统亮暗模式；通过 `SystemParametersInfo(SPI_SETDESKWALLPAPER)` 设置壁纸（拉伸填充），并附带托盘图标。
- `gui\wallpaper-console.ps1` 是 WinForms 控制台，只负责读写配置/状态文件和向后台传参（`-Next` / `-ApplyNow`），本身不常驻。
- `gui\ui-kit.cs` 是控制台用到的自定义控件（圆角卡片、胶囊标签、扁平按钮）。

```
aurawall/
├─ wallpaper-mode-sync.ps1    # 后台监听 + 托盘
├─ start-wallpaper-sync.vbs   # 无窗口启动监听
├─ next-wallpaper.vbs         # 无窗口「换下一张」入口（右键菜单调用）
├─ install.ps1                # 安装 / 卸载脚本
├─ wallpaper.ico              # 右键菜单图标
├─ gui/
│  ├─ wallpaper-console.ps1   # 壁纸控制台
│  ├─ console.vbs             # 无窗口打开控制台
│  ├─ ui-kit.cs               # 自定义控件
│  ├─ console.ico
│  └─ icons/                  # 界面图标
├─ dark/                      # 暗色壁纸（图片不入库）
└─ light/                     # 亮色壁纸（图片不入库）
```

## 说明

- 仓库不含任何壁纸图片，请自备图片放进 `dark\` / `light\`。
- 两个 `.ps1` 文件内含中文，需保存为 **UTF-8 with BOM**（Windows PowerShell 5.1 的要求），修改时请注意编码。
- 只支持 Windows 桌面；只改了当前用户的壁纸与注册表项（`HKCU`）。

## License

[MIT](LICENSE)
