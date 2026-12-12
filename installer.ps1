param(
    [string]$SelfTestDir = ""
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PayloadDir = Join-Path $ScriptDir "payload"

function Resolve-Win64Dir([string]$inputPath) {
    if ([string]::IsNullOrWhiteSpace($inputPath)) { return $null }
    $p = $inputPath.Trim().Trim('"').TrimEnd('\', '/')
    if (-not (Test-Path -LiteralPath $p)) { return $null }

    $c1 = Join-Path $p "PUKEY_GODDESS_SHOT_TRICK\Binaries\Win64"
    if (Test-Path -LiteralPath (Join-Path $c1 "PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe")) { return $c1 }

    $c2 = Join-Path $p "Binaries\Win64"
    if (Test-Path -LiteralPath (Join-Path $c2 "PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe")) { return $c2 }

    if (Test-Path -LiteralPath (Join-Path $p "PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe")) { return $p }

    return $null
}

function Find-GameRoot {
    $candidates = New-Object System.Collections.Generic.List[string]
    $steamRoots = New-Object System.Collections.Generic.List[string]
    foreach ($regPath in @("HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "HKLM:\SOFTWARE\Valve\Steam")) {
        try {
            if (Test-Path $regPath) {
                $item = Get-ItemProperty -Path $regPath -ErrorAction SilentlyContinue
                foreach ($prop in @("SteamPath", "InstallPath")) {
                    $val = $item.$prop
                    if (-not [string]::IsNullOrWhiteSpace($val)) {
                        $norm = $val -replace '/', '\'
                        if (-not $steamRoots.Contains($norm)) { $steamRoots.Add($norm) }
                    }
                }
            }
        } catch {}
    }

    $libRoots = New-Object System.Collections.Generic.List[string]
    foreach ($sr in $steamRoots) {
        if (-not $libRoots.Contains($sr)) { $libRoots.Add($sr) }
        $vdf = Join-Path $sr "steamapps\libraryfolders.vdf"
        if (Test-Path -LiteralPath $vdf) {
            try {
                $content = Get-Content -LiteralPath $vdf -Raw -Encoding UTF8
                foreach ($m in [regex]::Matches($content, '"path"\s+"([^"]+)"')) {
                    $lp = $m.Groups[1].Value -replace '\\\\', '\'
                    if (-not $libRoots.Contains($lp)) { $libRoots.Add($lp) }
                }
            } catch {}
        }
    }

    foreach ($lib in $libRoots) {
        $candidates.Add((Join-Path $lib "steamapps\common\PUKEY_GODDESS_SHOT_TRICK"))
    }
    foreach ($drive in @("C", "D", "E", "F", "G")) {
        $candidates.Add("${drive}:\SteamLibrary\steamapps\common\PUKEY_GODDESS_SHOT_TRICK")
        $candidates.Add("${drive}:\Steam\steamapps\common\PUKEY_GODDESS_SHOT_TRICK")
        $candidates.Add("${drive}:\Program Files (x86)\Steam\steamapps\common\PUKEY_GODDESS_SHOT_TRICK")
    }
    foreach ($c in $candidates) {
        if (Resolve-Win64Dir $c) { return $c }
    }
    return ""
}

function Test-GameRunning {
    return $null -ne (Get-Process -Name "PUKEY_GODDESS_SHOT_TRICK*" -ErrorAction SilentlyContinue)
}

function Install-Mod([string]$inputPath, [bool]$hideConsole, [bool]$isZh) {
    $win64 = Resolve-Win64Dir $inputPath
    if (-not $win64) {
        if ($isZh) { throw "未在所选目录找到游戏主程序（PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe），请重新选择游戏安装目录。" }
        else { throw "Game executable (PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe) not found in the selected folder." }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $PayloadDir "dwmapi.dll"))) {
        if ($isZh) { throw "安装包数据不完整（缺少 payload 文件），请完整解压压缩包后再运行。" }
        else { throw "Incomplete package (missing payload folder). Please extract the entire ZIP first." }
    }

    $ue4ssDst = Join-Path $win64 "ue4ss"
    $modsDst  = Join-Path $ue4ssDst "Mods"
    $hasExistingUe4ss = (Test-Path -LiteralPath (Join-Path $ue4ssDst "UE4SS.dll")) -and (Test-Path -LiteralPath (Join-Path $modsDst "mods.txt"))

    Copy-Item -LiteralPath (Join-Path $PayloadDir "dwmapi.dll") -Destination (Join-Path $win64 "dwmapi.dll") -Force
    New-Item -ItemType Directory -Force -Path $modsDst | Out-Null

    Copy-Item -LiteralPath (Join-Path $PayloadDir "ue4ss\UE4SS.dll") -Destination (Join-Path $ue4ssDst "UE4SS.dll") -Force
    Copy-Item -LiteralPath (Join-Path $PayloadDir "ue4ss\LICENSE") -Destination (Join-Path $ue4ssDst "LICENSE") -Force

    foreach ($sub in @("Default_UVTD_Configs", "MemberVarLayoutTemplates", "VTableLayoutTemplates", "UE4SS_SDK_Backends", "UE4SS_Signatures")) {
        $srcSub = Join-Path $PayloadDir "ue4ss\$sub"
        if (Test-Path -LiteralPath $srcSub) {
            Copy-Item -LiteralPath $srcSub -Destination $ue4ssDst -Recurse -Force
        }
    }

    foreach ($mod in @("shared", "Keybinds", "PukeyCheatMenu")) {
        $srcMod = Join-Path $PayloadDir "ue4ss\Mods\$mod"
        $dstMod = Join-Path $modsDst $mod
        if (Test-Path -LiteralPath $dstMod) { Remove-Item -LiteralPath $dstMod -Recurse -Force }
        Copy-Item -LiteralPath $srcMod -Destination $modsDst -Recurse -Force
    }

    $iniDst = Join-Path $ue4ssDst "UE4SS-settings.ini"
    if (-not (Test-Path -LiteralPath $iniDst)) {
        Copy-Item -LiteralPath (Join-Path $PayloadDir "ue4ss\UE4SS-settings.ini") -Destination $iniDst -Force
    }
    $iniText = Get-Content -LiteralPath $iniDst -Raw -Encoding UTF8
    $val = if ($hideConsole) { "0" } else { "1" }
    $iniText = $iniText -replace '(?m)^ConsoleEnabled\s*=\s*\d+', "ConsoleEnabled = $val"
    $iniText = $iniText -replace '(?m)^GuiConsoleEnabled\s*=\s*\d+', "GuiConsoleEnabled = $val"
    $iniText = $iniText -replace '(?m)^GuiConsoleVisible\s*=\s*\d+', "GuiConsoleVisible = 0"
    [System.IO.File]::WriteAllText($iniDst, $iniText, (New-Object System.Text.UTF8Encoding $false))

    $modsTxtDst = Join-Path $modsDst "mods.txt"
    if ($hasExistingUe4ss) {
        $mt = Get-Content -LiteralPath $modsTxtDst -Raw -Encoding UTF8
        if ($mt -match '(?m)^PukeyCheatMenu\s*:') {
            $mt = $mt -replace '(?m)^PukeyCheatMenu\s*:\s*\d+', 'PukeyCheatMenu : 1'
        } elseif ($mt -match '; Built-in keybinds') {
            $mt = $mt -replace '; Built-in keybinds', "PukeyCheatMenu : 1`r`n`r`n; Built-in keybinds"
        } else {
            $mt = "PukeyCheatMenu : 1`r`n" + $mt
        }
        [System.IO.File]::WriteAllText($modsTxtDst, $mt, (New-Object System.Text.UTF8Encoding $false))
    } else {
        Copy-Item -LiteralPath (Join-Path $PayloadDir "ue4ss\Mods\mods.txt") -Destination $modsTxtDst -Force
    }

    return $win64
}

function Uninstall-Mod([string]$inputPath, [bool]$isZh) {
    $win64 = Resolve-Win64Dir $inputPath
    if (-not $win64) {
        if ($isZh) { throw "未在所选目录找到游戏主程序，请重新选择游戏安装目录。" }
        else { throw "Game executable not found in the selected folder." }
    }
    $dwm = Join-Path $win64 "dwmapi.dll"
    $ue4ss = Join-Path $win64 "ue4ss"
    $removed = $false
    if (Test-Path -LiteralPath $dwm) { Remove-Item -LiteralPath $dwm -Force; $removed = $true }
    if (Test-Path -LiteralPath $ue4ss) { Remove-Item -LiteralPath $ue4ss -Recurse -Force; $removed = $true }
    return $removed
}

if (-not [string]::IsNullOrWhiteSpace($SelfTestDir)) {
    Write-Output "[SelfTest] Step 1: Fresh install"
    $w64 = Install-Mod $SelfTestDir $true $false
    if (-not (Test-Path (Join-Path $w64 "dwmapi.dll"))) { throw "dwmapi.dll missing" }
    if (-not (Test-Path (Join-Path $w64 "ue4ss\UE4SS.dll"))) { throw "UE4SS.dll missing" }
    if (-not (Test-Path (Join-Path $w64 "ue4ss\Mods\PukeyCheatMenu\Scripts\main.lua"))) { throw "main.lua missing" }
    $iniCheck = Get-Content (Join-Path $w64 "ue4ss\UE4SS-settings.ini") -Raw
    if ($iniCheck -notmatch 'ConsoleEnabled = 0') { throw "ConsoleEnabled not 0" }

    Write-Output "[SelfTest] Step 2: Update install preserving existing custom mod"
    $mtPath = Join-Path $w64 "ue4ss\Mods\mods.txt"
    Add-Content $mtPath "`r`nSomeOtherMod : 1"
    [void](Install-Mod $SelfTestDir $false $false)
    $mtCheck = Get-Content $mtPath -Raw
    if ($mtCheck -notmatch 'SomeOtherMod : 1' -or $mtCheck -notmatch 'PukeyCheatMenu : 1') { throw "mods.txt merge failed" }
    $iniCheck2 = Get-Content (Join-Path $w64 "ue4ss\UE4SS-settings.ini") -Raw
    if ($iniCheck2 -notmatch 'ConsoleEnabled = 1') { throw "ConsoleEnabled toggle failed" }

    Write-Output "[SelfTest] Step 3: Uninstall"
    $rem = Uninstall-Mod $SelfTestDir $false
    if (-not $rem) { throw "Uninstall returned false" }
    if ((Test-Path (Join-Path $w64 "dwmapi.dll")) -or (Test-Path (Join-Path $w64 "ue4ss"))) { throw "Leftover files after uninstall" }

    Write-Output "[SelfTest] ALL PASSED"
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try {
    Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public class DpiFix { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }'
    [DpiFix]::SetProcessDPIAware() | Out-Null
} catch {}

[System.Windows.Forms.Application]::EnableVisualStyles()
$script:isZh = [System.Globalization.CultureInfo]::CurrentUICulture.Name.StartsWith("zh", [System.StringComparison]::OrdinalIgnoreCase)

$form = New-Object System.Windows.Forms.Form
$form.ClientSize = New-Object System.Drawing.Size(560, 422)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(245, 246, 249)
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9.5)

$headerPanel = New-Object System.Windows.Forms.Panel
$headerPanel.Location = New-Object System.Drawing.Point(0, 0)
$headerPanel.Size = New-Object System.Drawing.Size(560, 68)
$headerPanel.BackColor = [System.Drawing.Color]::FromArgb(34, 24, 42)
$form.Controls.Add($headerPanel)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.ForeColor = [System.Drawing.Color]::FromArgb(255, 218, 110)
$lblTitle.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 12.5, [System.Drawing.FontStyle]::Bold)
$lblTitle.AutoSize = $true
$lblTitle.Location = New-Object System.Drawing.Point(20, 12)
$headerPanel.Controls.Add($lblTitle)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.ForeColor = [System.Drawing.Color]::FromArgb(205, 200, 215)
$lblSub.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 8.5)
$lblSub.AutoSize = $true
$lblSub.Location = New-Object System.Drawing.Point(22, 42)
$headerPanel.Controls.Add($lblSub)

$btnLang = New-Object System.Windows.Forms.Button
$btnLang.Location = New-Object System.Drawing.Point(478, 18)
$btnLang.Size = New-Object System.Drawing.Size(64, 30)
$btnLang.BackColor = [System.Drawing.Color]::FromArgb(62, 48, 78)
$btnLang.ForeColor = [System.Drawing.Color]::White
$btnLang.FlatStyle = "Flat"
$btnLang.FlatAppearance.BorderSize = 0
$headerPanel.Controls.Add($btnLang)

$grpInfo = New-Object System.Windows.Forms.GroupBox
$grpInfo.Location = New-Object System.Drawing.Point(20, 82)
$grpInfo.Size = New-Object System.Drawing.Size(520, 148)
$form.Controls.Add($grpInfo)

$lblInfo = New-Object System.Windows.Forms.Label
$lblInfo.Location = New-Object System.Drawing.Point(14, 22)
$lblInfo.Size = New-Object System.Drawing.Size(494, 118)
$lblInfo.ForeColor = [System.Drawing.Color]::FromArgb(45, 48, 56)
$grpInfo.Controls.Add($lblInfo)

$lblPath = New-Object System.Windows.Forms.Label
$lblPath.AutoSize = $true
$lblPath.Location = New-Object System.Drawing.Point(20, 242)
$form.Controls.Add($lblPath)

$txtPath = New-Object System.Windows.Forms.TextBox
$txtPath.Location = New-Object System.Drawing.Point(20, 266)
$txtPath.Size = New-Object System.Drawing.Size(424, 26)
$form.Controls.Add($txtPath)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Location = New-Object System.Drawing.Point(452, 264)
$btnBrowse.Size = New-Object System.Drawing.Size(88, 28)
$form.Controls.Add($btnBrowse)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(20, 298)
$lblStatus.Size = New-Object System.Drawing.Size(520, 24)
$lblStatus.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 8.8)
$form.Controls.Add($lblStatus)

$chkHideConsole = New-Object System.Windows.Forms.CheckBox
$chkHideConsole.Checked = $true
$chkHideConsole.AutoSize = $true
$chkHideConsole.Location = New-Object System.Drawing.Point(20, 328)
$form.Controls.Add($chkHideConsole)

$btnInstall = New-Object System.Windows.Forms.Button
$btnInstall.Location = New-Object System.Drawing.Point(20, 362)
$btnInstall.Size = New-Object System.Drawing.Size(252, 38)
$btnInstall.BackColor = [System.Drawing.Color]::FromArgb(42, 118, 220)
$btnInstall.ForeColor = [System.Drawing.Color]::White
$btnInstall.FlatStyle = "Flat"
$btnInstall.FlatAppearance.BorderSize = 0
$btnInstall.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnInstall)

$btnUninstall = New-Object System.Windows.Forms.Button
$btnUninstall.Location = New-Object System.Drawing.Point(288, 362)
$btnUninstall.Size = New-Object System.Drawing.Size(252, 38)
$btnUninstall.BackColor = [System.Drawing.Color]::FromArgb(228, 230, 236)
$btnUninstall.ForeColor = [System.Drawing.Color]::FromArgb(50, 52, 60)
$btnUninstall.FlatStyle = "Flat"
$btnUninstall.FlatAppearance.BorderSize = 0
$form.Controls.Add($btnUninstall)

function Update-PathStatus {
    $w64 = Resolve-Win64Dir $txtPath.Text
    if ($w64) {
        $installed = Test-Path -LiteralPath (Join-Path $w64 "ue4ss\Mods\PukeyCheatMenu\Scripts\main.lua")
        if ($installed) {
            $lblStatus.Text = if ($script:isZh) { "✓ 已识别游戏目录（当前状态：已安装作弊菜单，可点击更新或卸载）" } else { "OK: Game folder found (Status: Cheat menu installed - ready to update or uninstall)" }
            $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(22, 130, 62)
        } else {
            $lblStatus.Text = if ($script:isZh) { "✓ 已识别游戏目录（当前状态：未安装）" } else { "OK: Game folder found (Status: Not installed)" }
            $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(22, 110, 180)
        }
    } else {
        $lblStatus.Text = if ($script:isZh) { "× 未识别到游戏目录，请点击 [浏览...] 选择 PUKEY_GODDESS_SHOT_TRICK 文件夹" } else { "Not found: Click [Browse...] and select your PUKEY_GODDESS_SHOT_TRICK folder" }
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(196, 48, 48)
    }
}

function Apply-Language {
    if ($script:isZh) {
        $form.Text = "《酒鬼女神的酒诡》作弊菜单 安装工具"
        $lblTitle.Text = "《酒鬼女神的酒诡》F1 作弊菜单（中/英双语）"
        $lblSub.Text = "适用游戏：《酒鬼女神的酒诡》/ Drunken Goddess Reflux (Steam / UE 5.8)"
        $btnLang.Text = "EN"
        $grpInfo.Text = "功能简介（游戏内按 F1 打开/隐藏，支持一键切换中英文）"
        $lblInfo.Text = "• 防呕吐锁：正常积攒醉意打牌，但醉意锁在上限不会呕吐失败`r`n• 透视酒杯：在桌上每杯酒上方实时显示真实度数（收起菜单也生效）`r`n• 对手加酒：+5 / +10 / +30 三个独立按钮，直接给梵增加醉意`r`n• 一键灌醉：普通灌醉（正常赢）与 超醉（触发超醉）两个独立按钮`r`n• 增加硬币：+100 / +500 / +1000 独立按钮（对局与酒吧探索均可用）`r`n• 自选卡牌：全部酒诡卡与特殊卡随时加入手牌"
        $lblPath.Text = "游戏安装目录："
        $btnBrowse.Text = "浏览..."
        $chkHideConsole.Text = "隐藏启动时的黑色控制台窗口（推荐）"
        $btnInstall.Text = "一键安装 / 更新"
        $btnUninstall.Text = "一键卸载（恢复原版）"
    } else {
        $form.Text = "Drunken Goddess Reflux - Cheat Menu Installer"
        $lblTitle.Text = "Drunken Goddess Reflux F1 Cheat Menu (EN / CN)"
        $lblSub.Text = "For Drunken Goddess Reflux (Steam / UE 5.8)"
        $btnLang.Text = "中文"
        $grpInfo.Text = "Features (Press F1 in-game to toggle, EN/CN switchable)"
        $lblInfo.Text = "• Anti-Vomit Lock: Gain alcohol normally for cards, capped at max (never bust)`r`n• Glass X-Ray: Real-time alcohol degree overlay above every cup on the table`r`n• Add Opponent Alcohol: Independent +5 / +10 / +30 buttons for Fam`r`n• Instant Drunk: Separate Normal Win and Overkill buttons`r`n• Add Coins: +100 / +500 / +1000 buttons (works in match & bar search)`r`n• Card Spawner: Add any trick card or special card directly to your hand"
        $lblPath.Text = "Game Installation Folder:"
        $btnBrowse.Text = "Browse..."
        $chkHideConsole.Text = "Hide the black UE4SS console window on launch (Recommended)"
        $btnInstall.Text = "Install / Update"
        $btnUninstall.Text = "Uninstall (Restore Vanilla)"
    }
    Update-PathStatus
}

$detected = Find-GameRoot
if ($detected) { $txtPath.Text = $detected }
Apply-Language

$btnLang.Add_Click({
    $script:isZh = -not $script:isZh
    Apply-Language
})

$txtPath.Add_TextChanged({ Update-PathStatus })

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = if ($script:isZh) { "请选择《酒鬼女神的酒诡》游戏目录 (PUKEY_GODDESS_SHOT_TRICK)" } else { "Select the PUKEY_GODDESS_SHOT_TRICK game folder" }
    if (Test-Path -LiteralPath $txtPath.Text) { $dlg.SelectedPath = $txtPath.Text }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $txtPath.Text = $dlg.SelectedPath
        Update-PathStatus
    }
})

$btnInstall.Add_Click({
    if (Test-GameRunning) {
        $msg = if ($script:isZh) { "检测到游戏正在运行，请先退出游戏后再点击安装。" } else { "The game is currently running. Please close it first." }
        $cap = if ($script:isZh) { "请先关闭游戏" } else { "Close Game First" }
        [System.Windows.Forms.MessageBox]::Show($msg, $cap, "OK", "Warning") | Out-Null
        return
    }
    try {
        $btnInstall.Enabled = $false
        $btnUninstall.Enabled = $false
        $w64 = Install-Mod $txtPath.Text $chkHideConsole.Checked $script:isZh
        Update-PathStatus
        $msg = if ($script:isZh) { "安装成功！`r`n`r`n启动游戏后，在对局内按 F1 即可打开/隐藏双语作弊菜单。`r`n`r`n安装位置：`r`n$w64" } else { "Installed successfully!`r`n`r`nLaunch the game and press F1 during a match to toggle the cheat menu (auto CN/EN).`r`n`r`nInstalled to:`r`n$w64" }
        $cap = if ($script:isZh) { "安装完成" } else { "Success" }
        [System.Windows.Forms.MessageBox]::Show($msg, $cap, "OK", "Information") | Out-Null
    } catch {
        $pre = if ($script:isZh) { "安装失败：`r`n" } else { "Installation failed:`r`n" }
        $cap = if ($script:isZh) { "错误" } else { "Error" }
        [System.Windows.Forms.MessageBox]::Show($pre + $_.Exception.Message, $cap, "OK", "Error") | Out-Null
    } finally {
        $btnInstall.Enabled = $true
        $btnUninstall.Enabled = $true
    }
})

$btnUninstall.Add_Click({
    if (Test-GameRunning) {
        $msg = if ($script:isZh) { "检测到游戏正在运行，请先退出游戏后再点击卸载。" } else { "The game is currently running. Please close it first." }
        $cap = if ($script:isZh) { "请先关闭游戏" } else { "Close Game First" }
        [System.Windows.Forms.MessageBox]::Show($msg, $cap, "OK", "Warning") | Out-Null
        return
    }
    $q = if ($script:isZh) { "确定要卸载作弊菜单及 UE4SS 框架并恢复原版游戏吗？" } else { "Remove the cheat menu and UE4SS framework to restore the vanilla game?" }
    $qc = if ($script:isZh) { "确认卸载" } else { "Confirm Uninstall" }
    if ([System.Windows.Forms.MessageBox]::Show($q, $qc, "YesNo", "Question") -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    try {
        $btnInstall.Enabled = $false
        $btnUninstall.Enabled = $false
        $removed = Uninstall-Mod $txtPath.Text $script:isZh
        Update-PathStatus
        if ($removed) {
            $m = if ($script:isZh) { "卸载完成，游戏已恢复原版！" } else { "Uninstalled! The game has been restored to vanilla." }
            $c = if ($script:isZh) { "卸载成功" } else { "Uninstalled" }
            [System.Windows.Forms.MessageBox]::Show($m, $c, "OK", "Information") | Out-Null
        } else {
            $m = if ($script:isZh) { "游戏目录中未检测到已安装的 Mod 文件，无需卸载。" } else { "No installed mod files were found in this folder." }
            $c = if ($script:isZh) { "提示" } else { "Info" }
            [System.Windows.Forms.MessageBox]::Show($m, $c, "OK", "Information") | Out-Null
        }
    } catch {
        $pre = if ($script:isZh) { "卸载失败：`r`n" } else { "Uninstall failed:`r`n" }
        $cap = if ($script:isZh) { "错误" } else { "Error" }
        [System.Windows.Forms.MessageBox]::Show($pre + $_.Exception.Message, $cap, "OK", "Error") | Out-Null
    } finally {
        $btnInstall.Enabled = $true
        $btnUninstall.Enabled = $true
    }
})

[void]$form.ShowDialog()
