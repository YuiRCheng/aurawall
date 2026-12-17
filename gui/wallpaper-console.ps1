param([switch]$SmokeTest)

# Wallpaper Console - WinForms control panel for wallpaper-mode-sync.ps1
# Shows live status + log, lets you pick the dark / light source folders,
# change the rotation interval and control the background watcher.

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try {
    [System.Windows.Forms.Application]::SetHighDpiMode([System.Windows.Forms.HighDpiMode]::SystemAware) | Out-Null
} catch {
    Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();' -Name U -Namespace WX
    [WX.U]::SetProcessDPIAware() | Out-Null
}
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

$here = $PSScriptRoot
$kit  = Join-Path $here 'ui-kit.cs'
if (-not ('CardPanel' -as [type])) {
    Add-Type -Path $kit -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing'
}

$root       = Split-Path -Parent $here
$syncScript = Join-Path $root 'wallpaper-mode-sync.ps1'
$configPath = Join-Path $root 'config.json'
$statePath  = Join-Path $root 'state.json'
$logPath    = Join-Path $root 'sync.log'
$nextVbs    = Join-Path $root 'next-wallpaper.vbs'
$startVbs   = Join-Path $root 'start-wallpaper-sync.vbs'
$icoPath    = Join-Path $here 'console.ico'
$iconDir    = Join-Path $here 'icons'

# ---------- theme & i18n ----------
$script:isDark = $false
$script:isEn = $false
$script:themePref = 'auto'

function T([string]$zh, [string]$en) {
    if ($script:isEn) { return $en } else { return $zh }
}

function Test-SystemDark {
    try {
        $p = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop
        return ($p.AppsUseLightTheme -eq 0)
    } catch { return $false }
}

function Set-Palette([bool]$dark) {
    $script:isDark = $dark
    if ($dark) {
        $script:accent     = [System.Drawing.Color]::FromArgb(99, 102, 241)
        $script:accentDk   = [System.Drawing.Color]::FromArgb(79, 70, 229)
        $script:accentSoft = [System.Drawing.Color]::FromArgb(49, 46, 129)
        $script:ink        = [System.Drawing.Color]::FromArgb(248, 250, 252)
        $script:muted      = [System.Drawing.Color]::FromArgb(203, 213, 225)
        $script:faint      = [System.Drawing.Color]::FromArgb(148, 163, 184)
        $script:pageBg     = [System.Drawing.Color]::FromArgb(15, 23, 42)
        $script:cardBg     = [System.Drawing.Color]::FromArgb(30, 41, 59)
        $script:line       = [System.Drawing.Color]::FromArgb(51, 65, 85)
        $script:lineStrong = [System.Drawing.Color]::FromArgb(71, 85, 105)
        $script:hoverBg    = [System.Drawing.Color]::FromArgb(51, 65, 85)
        $script:consoleBg  = [System.Drawing.Color]::FromArgb(11, 17, 32)
        $script:consoleFg  = [System.Drawing.Color]::FromArgb(226, 232, 240)
    } else {
        $script:accent     = [System.Drawing.Color]::FromArgb(79, 70, 229)
        $script:accentDk   = [System.Drawing.Color]::FromArgb(67, 56, 202)
        $script:accentSoft = [System.Drawing.Color]::FromArgb(238, 242, 255)
        $script:ink        = [System.Drawing.Color]::FromArgb(15, 23, 42)
        $script:muted      = [System.Drawing.Color]::FromArgb(71, 85, 105)
        $script:faint      = [System.Drawing.Color]::FromArgb(148, 163, 184)
        $script:pageBg     = [System.Drawing.Color]::FromArgb(245, 247, 250)
        $script:cardBg     = [System.Drawing.Color]::FromArgb(255, 255, 255)
        $script:line       = [System.Drawing.Color]::FromArgb(226, 232, 240)
        $script:lineStrong = [System.Drawing.Color]::FromArgb(203, 213, 225)
        $script:hoverBg    = [System.Drawing.Color]::FromArgb(241, 245, 249)
        $script:consoleBg  = [System.Drawing.Color]::FromArgb(15, 23, 42)
        $script:consoleFg  = [System.Drawing.Color]::FromArgb(226, 232, 240)
    }
}

Set-Palette (Test-SystemDark)

$imgExt = @('.jpg', '.jpeg', '.png', '.bmp')

function Get-Icon([string]$name, [string]$color, [int]$size) {
    $p = Join-Path $iconDir ('{0}-{1}-{2}.png' -f $name, $color, $size)
    if (Test-Path -LiteralPath $p) {
        try { return [System.Drawing.Image]::FromFile($p) } catch {}
    }
    return $null
}

# ---------- data helpers ----------

function Get-ConfigData {
    $cfg = @{
        DarkDir         = (Join-Path $root 'dark')
        LightDir        = (Join-Path $root 'light')
        IntervalMinutes = 30
        LightRotate     = $false
        UiTheme         = 'auto'
        UiLang          = 'zh'
    }
    if (Test-Path -LiteralPath $configPath) {
        try {
            $j = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
            if ($j.DarkDir)                   { $cfg.DarkDir = [string]$j.DarkDir }
            if ($j.LightDir)                  { $cfg.LightDir = [string]$j.LightDir }
            if ($null -ne $j.IntervalMinutes) { $cfg.IntervalMinutes = [int]$j.IntervalMinutes }
            if ($null -ne $j.LightRotate)     { $cfg.LightRotate = [bool]$j.LightRotate }
            if ($j.UiTheme)                   { $cfg.UiTheme = [string]$j.UiTheme }
            if ($j.UiLang)                    { $cfg.UiLang = [string]$j.UiLang }
        } catch {}
    }
    if ($cfg.IntervalMinutes -lt 1) { $cfg.IntervalMinutes = 30 }
    $cfg
}

$initCfg = Get-ConfigData
$script:themePref = if ($initCfg.UiTheme -in @('auto','light','dark')) { [string]$initCfg.UiTheme } else { 'auto' }
if ($script:themePref -eq 'dark') { Set-Palette $true }
elseif ($script:themePref -eq 'light') { Set-Palette $false }
else { Set-Palette (Test-SystemDark) }
$script:isEn = ($initCfg.UiLang -eq 'en')

function Save-ConfigData($cfg) {
    $tmp = "$configPath.tmp"
    $cfg | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $configPath -Force
}

function Get-StateData {
    $obj = [pscustomobject]@{
        Mode       = ''
        DarkIndex  = -1
        LightIndex = -1
        NextRotate = [int64]0
        Paused     = $false
    }
    if (Test-Path -LiteralPath $statePath) {
        try {
            $j = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
            if ($j.Mode)                  { $obj.Mode = [string]$j.Mode }
            if ($null -ne $j.DarkIndex)   { $obj.DarkIndex = [int]$j.DarkIndex }
            if ($null -ne $j.LightIndex)  { $obj.LightIndex = [int]$j.LightIndex }
            if ($null -ne $j.NextRotate)  { $obj.NextRotate = [int64]$j.NextRotate }
            if ($null -ne $j.Paused)      { $obj.Paused = [bool]$j.Paused }
        } catch {}
    }
    $obj
}

function Save-StateData($st) {
    try {
        $tmp = "$statePath.tmp"
        $st | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding ASCII
        Move-Item -LiteralPath $tmp -Destination $statePath -Force
    } catch {}
}

function Get-CurrentMode {
    try {
        $p = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        if ($p.AppsUseLightTheme -eq 0 -and $p.SystemUsesLightTheme -eq 0) { 'dark' } else { 'light' }
    } catch { 'light' }
}

function Get-WallpaperPath {
    try {
        $p = (Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -ErrorAction Stop).Wallpaper
        if ($p) { return ([string]$p).Trim('"') }
    } catch {}
    return ''
}

function Get-ImageList([string]$dir, [bool]$lightMode) {
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { return @() }
    $files = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
        Where-Object { $imgExt -contains $_.Extension.ToLowerInvariant() })
    if ($lightMode) { $files = @($files | Where-Object { $_.Name -notlike 'light-*' }) }
    @($files | Sort-Object Name)
}

function Test-WatcherRunning {
    try {
        $m = [System.Threading.Mutex]::OpenExisting('Local\WallpaperModeSync')
        try { } finally { $m.Dispose() }
        return $true
    } catch { return $false }
}

function Start-Watcher {
    if (Test-Path -LiteralPath $startVbs) {
        Start-Process -FilePath 'wscript.exe' -ArgumentList ('"' + $startVbs + '"') -WindowStyle Hidden
    } else {
        Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -WindowStyle Hidden -File "' + $syncScript + '"') -WindowStyle Hidden
    }
}

function Invoke-SyncScript([string]$arg) {
    Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -WindowStyle Hidden -File "' + $syncScript + '" ' + $arg) -WindowStyle Hidden
}

# ---------- DPI scale helper ----------
$gTmp = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
$script:uiScale = [Math]::Max(1.0, $gTmp.DpiX / 96.0)
$gTmp.Dispose()

function S([double]$px) {
    return [int][Math]::Round($px * $script:uiScale)
}

# ---------- form ----------

$fontUI = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

function New-TextLabel($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h,
                       [float]$size, [bool]$bold, $color) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text
    $l.Location = New-Object System.Drawing.Point((S $x), (S $y))
    $l.Size = New-Object System.Drawing.Size((S $w), (S $h))
    $style = if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    $l.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', $size, $style)
    $l.ForeColor = $color
    $l.BackColor = [System.Drawing.Color]::Transparent
    $l.AutoEllipsis = $true
    $parent.Controls.Add($l)
    return $l
}

$script:allButtons = New-Object System.Collections.ArrayList

function New-FlatButton([string]$text, [int]$x, [int]$y, [int]$w, [int]$h,
                        [bool]$primary, [string]$glyphName) {
    $b = New-Object FlatButton
    $b.Text = $text
    $b.SetBounds((S $x), (S $y), (S $w), (S $h))
    $b.Primary = $primary
    $b.Radius = S 8
    $b.Accent = $script:accent
    $b.AccentDark = $script:accentDk
    $b.AccentSoft = $script:accentSoft
    $b.Line = $script:lineStrong
    $b.Ink = $script:ink
    $b.NormalFill = $script:cardBg
    $b.HoverFill = $script:hoverBg
    $b.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
    $color = if ($primary) { 'white' } else { 'ink' }
    $img = if ($primary -and $glyphName) { Get-Icon $glyphName $color 20 } else { $null }
    if ($img) { $b.Glyph = $img }
    if ($primary) { $b.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter }
    [void]$script:allButtons.Add($b)
    return $b
}

$form = New-Object System.Windows.Forms.Form
$form.Text = T '昼夜壁纸 · AuraWall' 'AuraWall'
$form.ClientSize = New-Object System.Drawing.Size((S 860), (S 720))
$form.StartPosition = 'Manual'
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
$form.FormBorderStyle = 'Sizable'
$form.MaximizeBox = $true
$form.MinimumSize = New-Object System.Drawing.Size((S 800), (S 660))
$form.BackColor = $pageBg
$form.Font = $fontUI
if (Test-Path -LiteralPath $icoPath) {
    try { $form.Icon = New-Object System.Drawing.Icon($icoPath) } catch {}
}

# ---- header ----
$headerPanel = New-Object System.Windows.Forms.Panel
$headerPanel.SetBounds(0, 0, (S 860), (S 84))
$headerPanel.BackColor = $cardBg
$headerPanel.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$form.Controls.Add($headerPanel)

$headerLine = New-Object System.Windows.Forms.Panel
$headerLine.SetBounds(0, (S 83), (S 860), 1)
$headerLine.BackColor = $line
$headerLine.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$headerPanel.Controls.Add($headerLine)

$picApp = New-Object System.Windows.Forms.PictureBox
$picApp.Location = New-Object System.Drawing.Point((S 24), (S 20))
$picApp.Size = New-Object System.Drawing.Size((S 42), (S 42))
$picApp.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$picApp.BackColor = [System.Drawing.Color]::Transparent
$appPng = Join-Path $iconDir 'app-128.png'
if (Test-Path -LiteralPath $appPng) {
    try { $picApp.Image = [System.Drawing.Image]::FromFile($appPng) } catch {}
}
$headerPanel.Controls.Add($picApp)

$lblTitle = New-TextLabel $headerPanel (T '昼夜壁纸 · AuraWall' 'AuraWall') 78 16 210 34 14 $true $ink
$lblTag = New-Object PillLabel
$lblTag.Text = T '自动轮换' 'Auto Sync'
$lblTag.FillColor = $accentSoft
$lblTag.TextColor = if ($script:isDark) { [System.Drawing.Color]::White } else { $accent }
$lblTag.Radius = S 12
$lblTag.SetBounds((S 292), (S 21), (S 84), (S 24))
$headerPanel.Controls.Add($lblTag)

$lblSub   = New-TextLabel $headerPanel (T '跟随系统亮暗模式自动轮换桌面壁纸' 'Auto-rotate desktop wallpapers by system theme') 78 52 440 22 8.5 $false $muted

$pillMode = New-Object PillLabel
$pillMode.Text = T '亮色模式' 'Light Mode'
$pillMode.Radius = S 14
$pillMode.SetBounds((S 548), (S 26), (S 132), (S 28))
$pillMode.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$headerPanel.Controls.Add($pillMode)

$btnThemeTxt = if ($script:themePref -eq 'auto') { T '🌓 自动' '🌓 Auto' } elseif ($script:themePref -eq 'dark') { T '🌙 深色' '🌙 Dark' } else { T '☀ 浅色' '☀ Light' }
$btnTheme = New-FlatButton $btnThemeTxt 688 26 78 28 $false ''
$btnTheme.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$headerPanel.Controls.Add($btnTheme)

$btnLangTxt = if ($script:isEn) { '中文' } else { 'EN' }
$btnLang = New-FlatButton $btnLangTxt 774 26 62 28 $false ''
$btnLang.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$headerPanel.Controls.Add($btnLang)

$form.Add_Load({ [DwmHelper]::ApplyWindowFrame($form.Handle, $script:isDark) })

# ---- status card ----
$cardStatus = New-Object CardPanel
$cardStatus.Radius = S 10
$cardStatus.SetBounds((S 24), (S 98), (S 812), (S 132))
$cardStatus.BackColor = $cardBg
$form.Controls.Add($cardStatus)

$lblWallHdr = New-TextLabel $cardStatus (T '当前壁纸' 'Current Wallpaper') 22 14 300 22 8.5 $false $faint
$lblWall = New-TextLabel $cardStatus '—' 20 38 500 36 12.5 $true $ink
$lblNext = New-TextLabel $cardStatus (T '自动轮换：—' 'Auto rotate: —') 22 82 500 24 9 $false $muted

$picture = New-Object System.Windows.Forms.PictureBox
$picture.Location = New-Object System.Drawing.Point((S 554), (S 10))
$picture.Size = New-Object System.Drawing.Size((S 238), (S 112))
$picture.BackColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(38, 51, 71) } else { [System.Drawing.Color]::FromArgb(241, 245, 249) }
$picture.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$cardStatus.Controls.Add($picture)

# ---- source card ----
$cardSrc = New-Object CardPanel
$cardSrc.Radius = S 10
$cardSrc.SetBounds((S 24), (S 242), (S 812), (S 162))
$cardSrc.BackColor = $cardBg
$cardSrc.BorderColor = $line
$form.Controls.Add($cardSrc)

$lblSrcHdr = New-TextLabel $cardSrc (T '壁纸源' 'Sources') 20 12 200 24 10.5 $true $ink
$lblCounts = New-TextLabel $cardSrc '' 510 14 282 22 8.5 $false $faint
$lblCounts.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight

$lblDarkHdr = New-TextLabel $cardSrc (T '暗色源' 'Dark Dir') 20 48 68 24 9 $false $muted
$tbDark = New-Object System.Windows.Forms.TextBox
$tbDark.Location = New-Object System.Drawing.Point((S 92), (S 46))
$tbDark.Size = New-Object System.Drawing.Size((S 450), (S 26))
$tbDark.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$tbDark.BackColor = $cardBg
$tbDark.ForeColor = $ink
$cardSrc.Controls.Add($tbDark)

$btnBrowseDark = New-FlatButton (T '浏览' 'Browse') 550 44 76 30 $false ''
$cardSrc.Controls.Add($btnBrowseDark)
$btnOpenDarkSrc = New-FlatButton (T '打开' 'Open') 632 44 76 30 $false ''
$cardSrc.Controls.Add($btnOpenDarkSrc)
$btnUseDark = New-FlatButton (T '应用' 'Apply') 714 44 78 30 $false ''
$cardSrc.Controls.Add($btnUseDark)

$lblLightHdr = New-TextLabel $cardSrc (T '亮色源' 'Light Dir') 20 88 68 24 9 $false $muted
$tbLight = New-Object System.Windows.Forms.TextBox
$tbLight.Location = New-Object System.Drawing.Point((S 92), (S 86))
$tbLight.Size = New-Object System.Drawing.Size((S 450), (S 26))
$tbLight.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$tbLight.BackColor = $cardBg
$tbLight.ForeColor = $ink
$cardSrc.Controls.Add($tbLight)

$btnBrowseLight = New-FlatButton (T '浏览' 'Browse') 550 84 76 30 $false ''
$cardSrc.Controls.Add($btnBrowseLight)
$btnOpenLightSrc = New-FlatButton (T '打开' 'Open') 632 84 76 30 $false ''
$cardSrc.Controls.Add($btnOpenLightSrc)
$btnUseLight = New-FlatButton (T '应用' 'Apply') 714 84 78 30 $false ''
$cardSrc.Controls.Add($btnUseLight)

$divider = New-Object System.Windows.Forms.Panel
$divider.Location = New-Object System.Drawing.Point((S 20), (S 122))
$divider.Size = New-Object System.Drawing.Size((S 772), 1)
$divider.BackColor = $line
$cardSrc.Controls.Add($divider)

$picClock = New-Object System.Windows.Forms.PictureBox
$picClock.Location = New-Object System.Drawing.Point((S 20), (S 132))
$picClock.Size = New-Object System.Drawing.Size((S 18), (S 18))
$picClock.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$picClock.Image = Get-Icon 'clock' 'muted' 20
$cardSrc.Controls.Add($picClock)

$numInterval = New-Object System.Windows.Forms.NumericUpDown
$numInterval.Location = New-Object System.Drawing.Point((S 46), (S 128))
$numInterval.Size = New-Object System.Drawing.Size((S 60), (S 26))
$numInterval.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$numInterval.BackColor = $cardBg
$numInterval.ForeColor = $ink
$numInterval.Minimum = 1
$numInterval.Maximum = 1440
$numInterval.Value = 30
$cardSrc.Controls.Add($numInterval)

$lblMinHdr = New-TextLabel $cardSrc (T '分钟' 'min') 112 130 46 24 9 $false $muted

$chkLightRotate = New-Object System.Windows.Forms.CheckBox
$chkLightRotate.Text = T '亮色模式也按间隔轮换' 'Also rotate in Light mode'
$chkLightRotate.Location = New-Object System.Drawing.Point((S 162), (S 129))
$chkLightRotate.Size = New-Object System.Drawing.Size((S 230), (S 24))
$chkLightRotate.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$chkLightRotate.BackColor = [System.Drawing.Color]::Transparent
$chkLightRotate.ForeColor = $muted
$cardSrc.Controls.Add($chkLightRotate)

$btnSaveSettings = New-FlatButton (T '保存设置' 'Save') 668 125 124 32 $true 'check'
$cardSrc.Controls.Add($btnSaveSettings)

# ---- control row ----
$btnNext = New-FlatButton (T '换下一张' 'Next') 24 414 194 44 $true 'next'
$form.Controls.Add($btnNext)
$btnPause = New-FlatButton (T '暂停轮换' 'Pause') 230 414 194 44 $false ''
$form.Controls.Add($btnPause)
$btnApply = New-FlatButton (T '立即应用' 'Apply Now') 436 414 194 44 $false ''
$form.Controls.Add($btnApply)
$btnRestart = New-FlatButton (T '重启后台' 'Restart') 642 414 194 44 $false ''
$form.Controls.Add($btnRestart)

# ---- log card ----
$cardLog = New-Object CardPanel
$cardLog.Radius = S 10
$cardLog.SetBounds((S 24), (S 468), (S 812), (S 212))
$cardLog.BackColor = $cardBg
$cardLog.BorderColor = $line
$form.Controls.Add($cardLog)

$lblLogHdr = New-TextLabel $cardLog (T '运行日志' 'Activity Log') 20 12 200 24 10.5 $true $ink

$btnScrollEnd = New-FlatButton (T '滚动到底' 'Bottom') 588 10 96 28 $false ''
$cardLog.Controls.Add($btnScrollEnd)
$btnOpenLog = New-FlatButton (T '打开日志' 'Open Log') 692 10 96 28 $false ''
$cardLog.Controls.Add($btnOpenLog)

$tbLog = New-Object System.Windows.Forms.RichTextBox
$tbLog.Location = New-Object System.Drawing.Point((S 14), (S 44))
$tbLog.Size = New-Object System.Drawing.Size((S 784), (S 154))
$tbLog.BackColor = $consoleBg
$tbLog.ForeColor = $consoleFg
$tbLog.BorderStyle = [System.Windows.Forms.BorderStyle]::None
$tbLog.Font = New-Object System.Drawing.Font('Consolas', 9)
$tbLog.ReadOnly = $true
$tbLog.WordWrap = $false
$tbLog.DetectUrls = $false
$tbLog.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::ForcedVertical
$cardLog.Controls.Add($tbLog)

# ---- footer ----
$lblSvc = New-TextLabel $form '' 24 688 580 24 8.5 $false $muted
$lblTime = New-TextLabel $form '' 736 688 100 24 8.5 $false $faint
$lblTime.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight

function Apply-ThemeAndLang {
    $form.Text = T '昼夜壁纸 · AuraWall' 'AuraWall'
    $form.BackColor = $script:pageBg
    $headerPanel.BackColor = $script:cardBg
    $headerLine.BackColor = $script:line
    $lblTitle.Text = T '昼夜壁纸 · AuraWall' 'AuraWall'
    $lblTitle.ForeColor = $script:ink
    $lblTag.Text = T '自动轮换' 'Auto Sync'
    $lblTag.FillColor = $script:accentSoft
    $lblTag.TextColor = if ($script:isDark) { [System.Drawing.Color]::White } else { $script:accent }
    $lblTag.Invalidate()
    $lblSub.Text = T '跟随系统亮暗模式自动轮换桌面壁纸' 'Auto-rotate desktop wallpapers by system theme'
    $lblSub.ForeColor = $script:muted

    $btnTheme.Text = if ($script:themePref -eq 'auto') { T '🌓 自动' '🌓 Auto' } elseif ($script:themePref -eq 'dark') { T '🌙 深色' '🌙 Dark' } else { T '☀ 浅色' '☀ Light' }
    $btnLang.Text = if ($script:isEn) { '中文' } else { 'EN' }

    foreach ($c in @($cardStatus, $cardSrc, $cardLog)) {
        $c.BackColor = $script:cardBg
        $c.BorderColor = $script:line
        $c.Invalidate()
    }
    $picture.BackColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(38, 51, 71) } else { [System.Drawing.Color]::FromArgb(241, 245, 249) }
    $divider.BackColor = $script:line

    $lblWallHdr.Text = T '当前壁纸' 'Current Wallpaper'; $lblWallHdr.ForeColor = $script:faint
    $lblWall.ForeColor = $script:ink
    $lblNext.ForeColor = $script:muted
    $lblSrcHdr.Text = T '壁纸源' 'Sources'; $lblSrcHdr.ForeColor = $script:ink
    $lblCounts.ForeColor = $script:faint
    $lblDarkHdr.Text = T '暗色源' 'Dark Dir'; $lblDarkHdr.ForeColor = $script:muted
    $lblLightHdr.Text = T '亮色源' 'Light Dir'; $lblLightHdr.ForeColor = $script:muted
    $lblMinHdr.Text = T '分钟' 'min'; $lblMinHdr.ForeColor = $script:muted
    $chkLightRotate.Text = T '亮色模式也按间隔轮换' 'Also rotate in Light mode'; $chkLightRotate.ForeColor = $script:muted
    $lblLogHdr.Text = T '运行日志' 'Activity Log'; $lblLogHdr.ForeColor = $script:ink
    $lblTime.ForeColor = $script:faint

    $tbDark.BackColor = $script:cardBg; $tbDark.ForeColor = $script:ink
    $tbLight.BackColor = $script:cardBg; $tbLight.ForeColor = $script:ink
    $numInterval.BackColor = $script:cardBg; $numInterval.ForeColor = $script:ink
    $tbLog.BackColor = $script:consoleBg; $tbLog.ForeColor = $script:consoleFg

    $btnBrowseDark.Text = T '浏览' 'Browse'
    $btnOpenDarkSrc.Text = T '打开' 'Open'
    $btnUseDark.Text = T '应用' 'Apply'
    $btnBrowseLight.Text = T '浏览' 'Browse'
    $btnOpenLightSrc.Text = T '打开' 'Open'
    $btnUseLight.Text = T '应用' 'Apply'
    $btnSaveSettings.Text = T '保存设置' 'Save'
    $btnNext.Text = T '换下一张' 'Next'
    $btnApply.Text = T '立即应用' 'Apply Now'
    $btnRestart.Text = T '重启后台' 'Restart'
    $btnScrollEnd.Text = T '滚动到底' 'Bottom'
    $btnOpenLog.Text = T '打开日志' 'Open Log'

    foreach ($b in $script:allButtons) {
        $b.Accent = $script:accent
        $b.AccentDark = $script:accentDk
        $b.AccentSoft = $script:accentSoft
        $b.Line = $script:lineStrong
        $b.Ink = $script:ink
        $b.NormalFill = $script:cardBg
        $b.HoverFill = $script:hoverBg
        $b.Invalidate()
    }
    [DwmHelper]::ApplyWindowFrame($form.Handle, $script:isDark)
    Refresh-Status
}

$btnTheme.Add_Click({
    $order = @('auto', 'light', 'dark')
    $idx = [Array]::IndexOf($order, $script:themePref)
    if ($idx -lt 0) { $idx = 0 }
    $script:themePref = $order[($idx + 1) % $order.Count]
    if ($script:themePref -eq 'dark') { Set-Palette $true }
    elseif ($script:themePref -eq 'light') { Set-Palette $false }
    else { Set-Palette (Test-SystemDark) }
    $cfg = Get-ConfigData
    $cfg.UiTheme = $script:themePref
    Save-ConfigData $cfg
    Apply-ThemeAndLang
})

$btnLang.Add_Click({
    $script:isEn = -not $script:isEn
    $cfg = Get-ConfigData
    $cfg.UiLang = if ($script:isEn) { 'en' } else { 'zh' }
    Save-ConfigData $cfg
    Apply-ThemeAndLang
})

# 自适应：卡片宽度随窗口，日志区高度随窗口，底部状态贴底
$AN = [System.Windows.Forms.AnchorStyles]
$cardStatus.Anchor = $AN::Top -bor $AN::Left -bor $AN::Right
$cardSrc.Anchor    = $AN::Top -bor $AN::Left -bor $AN::Right
$cardLog.Anchor    = $AN::Top -bor $AN::Bottom -bor $AN::Left -bor $AN::Right
$lblWall.Anchor    = $AN::Top -bor $AN::Left -bor $AN::Right
$lblNext.Anchor    = $AN::Top -bor $AN::Left -bor $AN::Right
$picture.Anchor    = $AN::Top -bor $AN::Right
$lblCounts.Anchor  = $AN::Top -bor $AN::Right
$tbDark.Anchor     = $AN::Top -bor $AN::Left -bor $AN::Right
$tbLight.Anchor    = $AN::Top -bor $AN::Left -bor $AN::Right
$btnBrowseDark.Anchor   = $AN::Top -bor $AN::Right
$btnBrowseLight.Anchor  = $AN::Top -bor $AN::Right
$btnOpenDarkSrc.Anchor  = $AN::Top -bor $AN::Right
$btnOpenLightSrc.Anchor = $AN::Top -bor $AN::Right
$btnUseDark.Anchor      = $AN::Top -bor $AN::Right
$btnUseLight.Anchor     = $AN::Top -bor $AN::Right
$divider.Anchor    = $AN::Top -bor $AN::Left -bor $AN::Right
$btnSaveSettings.Anchor = $AN::Top -bor $AN::Right
$tbLog.Anchor      = $AN::Top -bor $AN::Bottom -bor $AN::Left -bor $AN::Right
$btnScrollEnd.Anchor = $AN::Top -bor $AN::Right
$btnOpenLog.Anchor   = $AN::Top -bor $AN::Right
$pillMode.Anchor   = $AN::Top -bor $AN::Right
$lblSvc.Anchor     = $AN::Bottom -bor $AN::Left
$lblTime.Anchor    = $AN::Bottom -bor $AN::Right

$script:lastPreviewPath = 
$script:lastLogText = ''
$script:lastSvcText = ''

function Refresh-Preview([string]$path) {
    if (-not $path -or $path -eq $script:lastPreviewPath) { return }
    if (-not (Test-Path -LiteralPath $path)) { return }
    try {
        $bytes = [System.IO.File]::ReadAllBytes($path)
        $ms = New-Object System.IO.MemoryStream(, $bytes)
        $src = [System.Drawing.Image]::FromStream($ms)
        $pw = [Math]::Max(236, $picture.Width)
        $ph = [Math]::Max(112, $picture.Height)
        $bmp = New-Object System.Drawing.Bitmap($src, $pw, $ph)
        $old = $picture.Image
        $picture.Image = $bmp
        if ($old) { $old.Dispose() }
        $src.Dispose()
        $ms.Dispose()
        $script:lastPreviewPath = $path
    } catch {}
}

function Refresh-Status {
    $cfg  = Get-ConfigData
    $mode = Get-CurrentMode
    $wall = Get-WallpaperPath
    $st   = Get-StateData

    if ($mode -eq 'dark') {
        $pillMode.Text = T '●  暗色模式' '●  Dark Mode'
        $pillMode.FillColor = $script:accentSoft
        $pillMode.TextColor = if ($script:isDark) { [System.Drawing.Color]::White } else { $script:accent }
    } else {
        $pillMode.Text = T '●  亮色模式' '●  Light Mode'
        $pillMode.FillColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(20, 83, 45) } else { [System.Drawing.Color]::FromArgb(220, 252, 231) }
        $pillMode.TextColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(134, 239, 172) } else { [System.Drawing.Color]::FromArgb(21, 128, 61) }
    }
    $pillMode.Invalidate()

    if ($wall) {
        $lblWall.Text = [System.IO.Path]::GetFileName($wall)
    } else {
        $lblWall.Text = T '未知' 'Unknown'
    }

    if ($st.Paused) {
        $lblNext.Text = T '自动轮换已暂停' 'Auto rotation paused'
    } elseif ($mode -eq 'dark' -or ($mode -eq 'light' -and $cfg.LightRotate)) {
        $nr = [int64]$st.NextRotate
        if ($nr -gt 0) {
            $dt = [DateTimeOffset]::FromUnixTimeSeconds($nr).LocalDateTime
            $mins = [Math]::Ceiling(($nr - [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) / 60)
            if ($mins -lt 0) { $mins = 0 }
            $lblNext.Text = if ($script:isEn) { ('Next rotation {0} · in ~{1} min' -f $dt.ToString('HH:mm'), [int]$mins) } else { ('下一次轮换 {0} · 约 {1} 分钟后' -f $dt.ToString('HH:mm'), [int]$mins) }
        } else {
            $lblNext.Text = T '下一次轮换 · 待计算' 'Next rotation · pending'
        }
    } else {
        $lblNext.Text = T '亮色模式下不自动轮换 · 手动切换' 'Manual in Light mode (auto-rotate off)'
    }

    if ($st.Paused) { $btnPause.Text = T '继续轮换' 'Resume' } else { $btnPause.Text = T '暂停轮换' 'Pause' }

    $darkFiles  = Get-ImageList $cfg.DarkDir $false
    $lightFiles = Get-ImageList $cfg.LightDir $true
    $lblCounts.Text = if ($script:isEn) { ('Dark {0} · Light {1}' -f $darkFiles.Count, $lightFiles.Count) } else { ('暗色 {0} 张 · 亮色 {1} 张' -f $darkFiles.Count, $lightFiles.Count) }

    if (Test-WatcherRunning) {
        $script:lastSvcText = if ($script:isEn) { ('●  Watcher running · Dark every {0} min' -f $cfg.IntervalMinutes) } else { ('●  后台服务运行中 · 暗色每 {0} 分钟轮换' -f $cfg.IntervalMinutes) }
        $lblSvc.ForeColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(134, 239, 172) } else { [System.Drawing.Color]::FromArgb(21, 128, 61) }
    } else {
        $script:lastSvcText = T '●  后台服务未运行 · 点击「重启后台」启动' '●  Watcher stopped · Click Restart'
        $lblSvc.ForeColor = if ($script:isDark) { [System.Drawing.Color]::FromArgb(252, 165, 165) } else { [System.Drawing.Color]::FromArgb(185, 28, 28) }
    }
    $lblSvc.Text = $script:lastSvcText

    Refresh-Preview $wall
}

function Refresh-Log {
    $text = ''
    if (Test-Path -LiteralPath $logPath) {
        try {
            $lines = @(Get-Content -LiteralPath $logPath -Tail 250 -ErrorAction SilentlyContinue)
            $text = ($lines -join "`r`n")
        } catch {}
    }
    if ($text -ne $script:lastLogText) {
        $atEnd = ($tbLog.SelectionStart -ge ($tbLog.TextLength - 2))
        $tbLog.Text = $text
        if ($atEnd) {
            $tbLog.SelectionStart = $tbLog.TextLength
            $tbLog.ScrollToCaret()
        }
        $script:lastLogText = $text
    }
}

function Use-SourceFolder([string]$which) {
    if ($which -eq 'dark') { $path = $tbDark.Text.Trim() } else { $path = $tbLight.Text.Trim() }
    if (-not $path -or -not (Test-Path -LiteralPath $path -PathType Container)) {
        [System.Windows.Forms.MessageBox]::Show('请选择一个存在的文件夹。', '壁纸控制台', 'OK', 'Warning') | Out-Null
        return
    }
    $files = Get-ImageList $path ($which -eq 'light')
    if ($files.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show('这个文件夹里没有 jpg / jpeg / png / bmp 图片。', '壁纸控制台', 'OK', 'Warning') | Out-Null
        return
    }
    $cfg = Get-ConfigData
    if ($which -eq 'dark') { $cfg.DarkDir = $path } else { $cfg.LightDir = $path }
    Save-ConfigData $cfg

    $st = Get-StateData
    if ($which -eq 'dark') { $st.DarkIndex = 0 } else { $st.LightIndex = 0 }
    Save-StateData $st

    Invoke-SyncScript '-ApplyNow'
    Refresh-Status
}

function Browse-Folder($textBox) {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = '选择壁纸文件夹'
    $dlg.ShowNewFolderButton = $false
    if ($textBox.Text -and (Test-Path -LiteralPath $textBox.Text)) { $dlg.SelectedPath = $textBox.Text }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $textBox.Text = $dlg.SelectedPath
    }
    $dlg.Dispose()
}

# ---------- events ----------

$btnBrowseDark.Add_Click({ Browse-Folder $tbDark })
$btnBrowseLight.Add_Click({ Browse-Folder $tbLight })
$btnOpenDarkSrc.Add_Click({
    $p = $tbDark.Text.Trim()
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { $p = (Get-ConfigData).DarkDir }
    if (Test-Path -LiteralPath $p) { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $p + '"') }
})
$btnOpenLightSrc.Add_Click({
    $p = $tbLight.Text.Trim()
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { $p = (Get-ConfigData).LightDir }
    if (Test-Path -LiteralPath $p) { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $p + '"') }
})
$btnUseDark.Add_Click({ Use-SourceFolder 'dark' })
$btnUseLight.Add_Click({ Use-SourceFolder 'light' })

$btnSaveSettings.Add_Click({
    try {
        $cfg = Get-ConfigData
        $cfg.IntervalMinutes = [int]$numInterval.Value
        $cfg.LightRotate = [bool]$chkLightRotate.Checked
        Save-ConfigData $cfg
        Invoke-SyncScript '-ApplyNow'
        Refresh-Status
    } catch {
        [System.Windows.Forms.MessageBox]::Show("保存失败：$_", '壁纸控制台', 'OK', 'Error') | Out-Null
    }
})

$btnNext.Add_Click({
    if (Test-Path -LiteralPath $nextVbs) {
        Start-Process -FilePath 'wscript.exe' -ArgumentList ('"' + $nextVbs + '"') -WindowStyle Hidden
    } else {
        Invoke-SyncScript '-Next'
    }
})

$btnPause.Add_Click({
    $st = Get-StateData
    $st.Paused = -not $st.Paused
    Save-StateData $st
    Refresh-Status
})

$btnApply.Add_Click({
    Invoke-SyncScript '-ApplyNow'
    Start-Sleep -Milliseconds 600
    Refresh-Status
})

$btnRestart.Add_Click({
    $lblSvc.Text = '正在重启后台服务…'
    try {
        $me = $PID
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.ProcessId -ne $me -and $_.CommandLine -and $_.CommandLine -like '*-File *wallpaper-mode-sync.ps1*' } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 500
        Start-Watcher
        Start-Sleep -Milliseconds 1200
    } catch {}
    Refresh-Status
})

$btnScrollEnd.Add_Click({
    $tbLog.SelectionStart = $tbLog.TextLength
    $tbLog.ScrollToCaret()
})

$btnOpenLog.Add_Click({
    if (Test-Path -LiteralPath $logPath) {
        Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $logPath + '"')
    }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.Add_Tick({
    Refresh-Status
    Refresh-Log
    $lblTime.Text = (Get-Date).ToString('HH:mm:ss')
})
$timer.Start()

$form.Add_Shown({
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.Location = New-Object System.Drawing.Point(
        ([int](($wa.Width - $form.Width) / 2) + $wa.X),
        ([int](($wa.Height - $form.Height) / 2) + $wa.Y))

    $cfg = Get-ConfigData
    $tbDark.Text = $cfg.DarkDir
    $tbLight.Text = $cfg.LightDir
    $numInterval.Value = [decimal]$cfg.IntervalMinutes
    $chkLightRotate.Checked = [bool]$cfg.LightRotate

    if (-not (Test-WatcherRunning)) { Start-Watcher }
    Refresh-Status
    Refresh-Log
})

if ($SmokeTest) {
    $cfg = Get-ConfigData
    $tbDark.Text = $cfg.DarkDir
    $tbLight.Text = $cfg.LightDir
    Refresh-Status
    Refresh-Log
    Write-Output 'SMOKE OK'
    $form.Dispose()
    return
}

[System.Windows.Forms.Application]::Run($form)
