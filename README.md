[English](README.md) | [简体中文](README.zh-CN.md)

# AuraWall

A tiny zero-dependency Windows tool that switches and rotates your desktop wallpaper based on the system light/dark theme. Built with the built-in Windows PowerShell 5.1 + WinForms — no runtime to install, no admin rights required.

![screenshot](docs/screenshot.png)

## Features

- **Follows the system theme**: reads `HKCU\...\Themes\Personalize` — light wallpapers in light mode, dark wallpapers in dark mode
- **Automatic rotation**: rotates through dark wallpapers at a set interval in dark mode (default 30 minutes); optional rotation in light mode too
- **Tray icon**: left-click = next wallpaper; right-click menu = next wallpaper / open wallpaper console / pause auto-rotation / open wallpaper folder / exit
- **Wallpaper console**: current wallpaper preview, light/dark source folders, rotation interval, pause / apply now / restart background, live log; supports dark/light UI and English/Chinese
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
