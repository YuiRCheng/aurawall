param([switch]$Uninstall)

# AuraWall installer: registers auto-start, desktop context menu and Start Menu shortcut,
# then starts the background watcher. Everything is per-user (HKCU), no admin needed.
# Usage:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall

$ErrorActionPreference = 'Stop'

$root      = Split-Path -Parent $MyInvocation.MyCommand.Path
$syncScript = Join-Path $root 'wallpaper-mode-sync.ps1'
$startVbs  = Join-Path $root 'start-wallpaper-sync.vbs'
$nextVbs   = Join-Path $root 'next-wallpaper.vbs'
$consoleVbs = Join-Path $root 'gui\console.vbs'
$consoleIco = Join-Path $root 'gui\console.ico'
$menuIco   = Join-Path $root 'wallpaper.ico'

$runKey    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runName   = 'AuraWall'
$shellKey  = 'HKCU:\Software\Classes\DesktopBackground\Shell\AuraWallNext'
$startMenu = Join-Path ([Environment]::GetFolderPath('Programs')) 'AuraWall.lnk'

function Stop-Watcher {
    $escaped = [regex]::Escape($syncScript)
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine -match $escaped } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

if ($Uninstall) {
    Remove-ItemProperty -LiteralPath $runKey -Name $runName -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $shellKey) { Remove-Item -LiteralPath $shellKey -Recurse -Force }
    if (Test-Path -LiteralPath $startMenu) { Remove-Item -LiteralPath $startMenu -Force }
    Stop-Watcher
    Write-Host 'AuraWall uninstalled. Wallpaper folders, config.json and logs are left untouched.'
    return
}

# make sure the two source folders exist
foreach ($d in @('dark', 'light')) {
    $p = Join-Path $root $d
    if (-not (Test-Path -LiteralPath $p)) { New-Item -ItemType Directory -Path $p | Out-Null }
}

# 1. auto-start at logon
if (-not (Test-Path -LiteralPath $runKey)) { New-Item -Path $runKey -Force | Out-Null }
Set-ItemProperty -LiteralPath $runKey -Name $runName -Value ('wscript.exe "' + $startVbs + '"')

# 2. desktop right-click menu item
New-Item -Path $shellKey -Force | Out-Null
Set-Item -LiteralPath $shellKey -Value '换下一张壁纸'
New-ItemProperty -LiteralPath $shellKey -Name Icon -Value $menuIco -PropertyType String -Force | Out-Null
New-ItemProperty -LiteralPath $shellKey -Name Position -Value 'Bottom' -PropertyType String -Force | Out-Null
$cmdKey = Join-Path $shellKey 'command'
New-Item -Path $cmdKey -Force | Out-Null
Set-Item -LiteralPath $cmdKey -Value ('wscript.exe "' + $nextVbs + '"')

# 3. Start Menu shortcut to the console
$wsh = New-Object -ComObject WScript.Shell
$lnk = $wsh.CreateShortcut($startMenu)
$lnk.TargetPath = 'wscript.exe'
$lnk.Arguments = '"' + $consoleVbs + '"'
$lnk.WorkingDirectory = Join-Path $root 'gui'
$lnk.IconLocation = $consoleIco
$lnk.Description = 'AuraWall 昼夜壁纸控制台'
$lnk.Save()

# 4. start the watcher now (mutex inside the script prevents duplicates)
Start-Process -FilePath 'wscript.exe' -ArgumentList ('"' + $startVbs + '"') -WindowStyle Hidden

Write-Host 'AuraWall installed.'
Write-Host ('  Folder : ' + $root)
Write-Host '  Next   : put wallpapers into dark\ and light\ (jpg / jpeg / png / bmp)'
Write-Host '  Console: Start Menu -> AuraWall  (or gui\console.vbs)'
Write-Host '  Remove : powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall'
