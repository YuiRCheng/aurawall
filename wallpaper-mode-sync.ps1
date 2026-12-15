# Wallpaper mode sync with a tray button.
# Dark mode  -> rotates through the dark source folder every N minutes (config)
# Light mode -> applies the light source folder; optional rotation when LightRotate=true
# Tray icon  -> left click = next wallpaper of the current mode; right click = menu
# Config     -> config.json next to this script (DarkDir, LightDir, IntervalMinutes, LightRotate)

param([switch]$Once, [switch]$Next, [switch]$ApplyNow)

$ErrorActionPreference = 'Stop'
$root       = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $root 'config.json'
$statePath  = Join-Path $root 'state.json'
$logPath    = Join-Path $root 'sync.log'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class NativeWallpaper {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
'@

function Write-Log([string]$msg) {
    try {
        Add-Content -LiteralPath $logPath -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg)
    } catch {}
}

function Get-Config {
    $cfg = @{
        DarkDir         = (Join-Path $root 'dark')
        LightDir        = (Join-Path $root 'light')
        IntervalMinutes = 30
        LightRotate     = $false
    }
    if (Test-Path -LiteralPath $configPath) {
        try {
            $j = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
            if ($j.DarkDir)                       { $cfg.DarkDir = [string]$j.DarkDir }
            if ($j.LightDir)                      { $cfg.LightDir = [string]$j.LightDir }
            if ($null -ne $j.IntervalMinutes)     { $cfg.IntervalMinutes = [int]$j.IntervalMinutes }
            if ($null -ne $j.LightRotate)         { $cfg.LightRotate = [bool]$j.LightRotate }
        } catch {}
    }
    if ($cfg.IntervalMinutes -lt 1) { $cfg.IntervalMinutes = 30 }
    $cfg
}

function Get-CurrentMode {
    try {
        $p = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        if ($p.AppsUseLightTheme -eq 0 -and $p.SystemUsesLightTheme -eq 0) { 'dark' } else { 'light' }
    } catch { 'light' }
}

function Set-Wallpaper([string]$path) {
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { Write-Log "skip missing wallpaper: $path"; return $false }
    try {
        Set-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10'
        Set-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name TileWallpaper  -Value '0'
        [NativeWallpaper]::SystemParametersInfo(0x0014, 0, $path, 0x3) | Out-Null
        Write-Log "applied: $path"
        return $true
    } catch {
        Write-Log "failed to set wallpaper: $path ($_)"
        return $false
    }
}

function Get-SetList([string]$dir, [switch]$LightMode) {
    $ext = @('.jpg', '.jpeg', '.png', '.bmp')
    $items = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
        Where-Object { $ext -contains $_.Extension.ToLowerInvariant() } |
        Sort-Object Name)
    if ($LightMode) { $items = @($items | Where-Object { $_.Name -notlike 'light-*' }) }
    $items
}

function Get-NowEpoch { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

$state = @{ Mode = ''; DarkIndex = -1; LightIndex = -1; NextRotate = 0; Paused = $false }
if (Test-Path -LiteralPath $statePath) {
    try {
        $loaded = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        if ($loaded.Mode)                  { $state.Mode = [string]$loaded.Mode }
        if ($null -ne $loaded.DarkIndex)   { $state.DarkIndex = [int]$loaded.DarkIndex }
        elseif ($null -ne $loaded.WallIndex) { $state.DarkIndex = [int]$loaded.WallIndex }
        if ($null -ne $loaded.LightIndex)  { $state.LightIndex = [int]$loaded.LightIndex }
        if ($null -ne $loaded.NextRotate)  { $state.NextRotate = [int64]$loaded.NextRotate }
        if ($null -ne $loaded.Paused)      { $state.Paused = [bool]$loaded.Paused }
    } catch {}
}

function Save-State {
    try {
        $tmp = "$statePath.tmp"
        $state | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding ASCII
        Move-Item -LiteralPath $tmp -Destination $statePath -Force
    } catch {}
}

function Invoke-SyncStep {
    try {
        $cfg = Get-Config
        $interval = [int64]$cfg.IntervalMinutes * 60

        # pick up changes made by a separate -Next run, the GUI, or by hand
        if (Test-Path -LiteralPath $statePath) {
            $loaded = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
            if ($loaded.Mode)                    { $state.Mode = [string]$loaded.Mode }
            if ($null -ne $loaded.DarkIndex)     { $state.DarkIndex = [int]$loaded.DarkIndex }
            if ($null -ne $loaded.LightIndex)    { $state.LightIndex = [int]$loaded.LightIndex }
            if ($null -ne $loaded.NextRotate)    { $state.NextRotate = [int64]$loaded.NextRotate }
            if ($null -ne $loaded.Paused)        { $state.Paused = [bool]$loaded.Paused }
        }
        $mode = Get-CurrentMode
        $now  = Get-NowEpoch

        if ($mode -ne $state.Mode) {
            if ($mode -eq 'dark') {
                $files = @(Get-SetList $cfg.DarkDir)
                if ($files.Count -gt 0) {
                    if ($state.DarkIndex -lt 0 -or $state.DarkIndex -ge $files.Count) { $state.DarkIndex = 0 }
                    Set-Wallpaper $files[$state.DarkIndex].FullName | Out-Null
                } else {
                    Write-Log "no wallpapers in dark source: $($cfg.DarkDir)"
                }
                $state.NextRotate = $now + $interval
            } else {
                $files = @(Get-SetList $cfg.LightDir -LightMode)
                if ($files.Count -gt 0) {
                    if ($state.LightIndex -lt 0 -or $state.LightIndex -ge $files.Count) { $state.LightIndex = 0 }
                    Set-Wallpaper $files[$state.LightIndex].FullName | Out-Null
                } else {
                    Write-Log "no wallpapers in light source: $($cfg.LightDir)"
                }
                $state.NextRotate = if ($cfg.LightRotate -and $files.Count -gt 1) { $now + $interval } else { 0 }
            }
            $state.Mode = $mode
            Save-State
            Write-Log "mode -> $mode"
        }
        elseif ($mode -eq 'dark' -and -not $state.Paused) {
            $files = @(Get-SetList $cfg.DarkDir)
            if ($files.Count -gt 0) {
                if ($state.NextRotate -le 0) {
                    $state.NextRotate = $now + $interval
                    Save-State
                } elseif ($now -ge $state.NextRotate) {
                    $state.DarkIndex = ([int]$state.DarkIndex + 1) % $files.Count
                    Set-Wallpaper $files[$state.DarkIndex].FullName | Out-Null
                    $state.NextRotate = $now + $interval
                    Save-State
                    Write-Log "rotation -> $($files[$state.DarkIndex].Name)"
                }
            }
        }
        elseif ($mode -eq 'light' -and -not $state.Paused -and $cfg.LightRotate) {
            $files = @(Get-SetList $cfg.LightDir -LightMode)
            if ($files.Count -gt 1) {
                if ($state.NextRotate -le 0) {
                    $state.NextRotate = $now + $interval
                    Save-State
                } elseif ($now -ge $state.NextRotate) {
                    $state.LightIndex = ([int]$state.LightIndex + 1) % $files.Count
                    Set-Wallpaper $files[$state.LightIndex].FullName | Out-Null
                    $state.NextRotate = $now + $interval
                    Save-State
                    Write-Log "rotation (light) -> $($files[$state.LightIndex].Name)"
                }
            }
        }
    } catch {
        Write-Log "loop error: $_"
    }
}

function Apply-Current {
    try {
        $cfg      = Get-Config
        $interval = [int64]$cfg.IntervalMinutes * 60
        $mode     = Get-CurrentMode
        $now      = Get-NowEpoch
        if ($mode -eq 'dark') {
            $files = @(Get-SetList $cfg.DarkDir)
            if ($files.Count -gt 0) {
                if ($state.DarkIndex -lt 0 -or $state.DarkIndex -ge $files.Count) { $state.DarkIndex = 0 }
                Set-Wallpaper $files[$state.DarkIndex].FullName | Out-Null
                $state.NextRotate = $now + $interval
            } else {
                Write-Log "apply-now: no wallpapers in dark source: $($cfg.DarkDir)"
            }
        } else {
            $files = @(Get-SetList $cfg.LightDir -LightMode)
            if ($files.Count -gt 0) {
                if ($state.LightIndex -lt 0 -or $state.LightIndex -ge $files.Count) { $state.LightIndex = 0 }
                Set-Wallpaper $files[$state.LightIndex].FullName | Out-Null
                $state.NextRotate = if ($cfg.LightRotate -and $files.Count -gt 1) { $now + $interval } else { 0 }
            } else {
                Write-Log "apply-now: no wallpapers in light source: $($cfg.LightDir)"
            }
        }
        $state.Mode = $mode
        Save-State
        Write-Log "apply-now -> $mode"
    } catch {
        Write-Log "apply-now error: $_"
    }
}

function Rotate-NextWallpaper {
    Invoke-SyncStep
    $cfg = Get-Config
    $interval = [int64]$cfg.IntervalMinutes * 60
    $mode = Get-CurrentMode
    try {
        if ($mode -eq 'dark') {
            $files = @(Get-SetList $cfg.DarkDir)
            if ($files.Count -eq 0) { return }
            if ($state.DarkIndex -lt 0 -or $state.DarkIndex -ge $files.Count) { $state.DarkIndex = $files.Count - 1 }
            $state.DarkIndex = ([int]$state.DarkIndex + 1) % $files.Count
            Set-Wallpaper $files[$state.DarkIndex].FullName | Out-Null
            $state.NextRotate = (Get-NowEpoch) + $interval
            Save-State
            Write-Log "manual next (dark) -> $($files[$state.DarkIndex].Name)"
        } else {
            $files = @(Get-SetList $cfg.LightDir -LightMode)
            if ($files.Count -eq 0) { return }
            if ($state.LightIndex -lt 0 -or $state.LightIndex -ge $files.Count) { $state.LightIndex = $files.Count - 1 }
            $state.LightIndex = ([int]$state.LightIndex + 1) % $files.Count
            Set-Wallpaper $files[$state.LightIndex].FullName | Out-Null
            if ($cfg.LightRotate -and $files.Count -gt 1) {
                $state.NextRotate = (Get-NowEpoch) + $interval
            }
            Save-State
            Write-Log "manual next (light) -> $($files[$state.LightIndex].Name)"
        }
    } catch {
        Write-Log "manual next error: $_"
    }
}

if ($ApplyNow) {
    Apply-Current
    exit 0
}

if ($Once -or $Next) {
    if ($Next) { Rotate-NextWallpaper } else { Invoke-SyncStep }
    exit 0
}

$createdNew = $false
$mutex = [System.Threading.Mutex]::new($true, 'Local\WallpaperModeSync', [ref]$createdNew)
if (-not $createdNew) { exit 0 }

# --- tray icon (teal ring, matches the wallpaper palette) ---
$script:trayBmp = New-Object System.Drawing.Bitmap 32, 32
$g = [System.Drawing.Graphics]::FromImage($script:trayBmp)
$g.SmoothingMode = 'AntiAlias'
$g.Clear([System.Drawing.Color]::Transparent)
$teal = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 32, 158, 156))
$g.FillEllipse($teal, 3, 3, 26, 26)
$ink = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 12, 32, 34))
$g.FillEllipse($ink, 10, 10, 12, 12)
$g.Dispose(); $teal.Dispose(); $ink.Dispose()
$trayIcon = [System.Drawing.Icon]::FromHandle($script:trayBmp.GetHicon())

$script:tray = New-Object System.Windows.Forms.NotifyIcon
$script:tray.Icon = $trayIcon
$script:tray.Text = '壁纸：左键换下一张'
$script:tray.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miNext  = $menu.Items.Add('换下一张壁纸')
$miKonsol = $menu.Items.Add('打开壁纸控制台')
$miPause = $menu.Items.Add('暂停自动轮换')
$miOpen  = $menu.Items.Add('打开壁纸文件夹')
$miExit  = $menu.Items.Add('退出托盘')
$script:tray.ContextMenuStrip = $menu

function Update-PauseMenu {
    if ($state.Paused) { $miPause.Text = '继续自动轮换' } else { $miPause.Text = '暂停自动轮换' }
}
Update-PauseMenu

$miNext.Add_Click({ Rotate-NextWallpaper })
$miKonsol.Add_Click({
    $gui = Join-Path $root 'gui\console.vbs'
    if (Test-Path -LiteralPath $gui) { Start-Process -FilePath 'wscript.exe' -ArgumentList ('"' + $gui + '"') -WindowStyle Hidden }
})
$miPause.Add_Click({
    $state.Paused = -not $state.Paused
    Save-State
    Update-PauseMenu
    Write-Log ("paused -> " + $state.Paused)
})
$miOpen.Add_Click({ Start-Process -FilePath 'explorer.exe' -ArgumentList $root })
$miExit.Add_Click({
    $script:tray.Visible = $false
    $script:tray.Dispose()
    Write-Log 'tray exit'
    [System.Windows.Forms.Application]::Exit()
})
$script:tray.Add_MouseClick({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Rotate-NextWallpaper }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({ Invoke-SyncStep })
$timer.Start()

Write-Log 'watcher started (tray)'
[System.Windows.Forms.Application]::Run()
