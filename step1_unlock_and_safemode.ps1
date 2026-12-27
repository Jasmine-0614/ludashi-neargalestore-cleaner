<#
.SYNOPSIS
    Stage 1 (Normal Mode): Unlock browser homepage, attempt built-in uninstallers,
    record hidden install paths, and optionally switch Windows into Safe Mode.
.DESCRIPTION
    Targeted remediation script for Ludashi / NearGaleStore (疾风应用市场) bundled
    by 抖音直播伴侣_bl402647370.exe.
.PARAMETER DryRun
    Preview detected items without uninstalling or modifying boot settings.
#>
[CmdletBinding()]
param(
    [switch]$DryRun
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# --- 1. Admin check ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Host "[错误] 请右键以【管理员身份运行】本脚本，或双击 01_Run_PreClean_SafeMode.bat 启动。" -ForegroundColor Red
    exit 1
}

# --- 2. Logging setup ---
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = Join-Path $env:USERPROFILE "Desktop\LudashiCleaner_Step1_$timestamp.log"
Start-Transcript -Path $logFile -Force | Out-Null

function Write-Step([string]$msg) {
    Write-Host "`n============================================================" -ForegroundColor Cyan
    Write-Host " $msg" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
}

function Ask-YesNo([string]$prompt, [bool]$defaultYes = $false) {
    $suffix = if ($defaultYes) { "[Y/n]" } else { "[y/N]" }
    $ans = Read-Host "$prompt $suffix"
    if ([string]::IsNullOrWhiteSpace($ans)) { return $defaultYes }
    return ($ans.Trim().ToLower() -in @("y", "yes"))
}

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "  鲁大师/疾风应用市场 流氓捆绑清除工具 - 第 1 步（正常模式）" -ForegroundColor Yellow
if ($DryRun) { Write-Host "  [预览模式 DryRun：仅检测不执行修改]" -ForegroundColor Magenta }
Write-Host "  日志文件: $logFile" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Yellow

# --- 3. Network disconnect warning ---
Write-Step "[1/6] 检查网络状态（强烈建议断网清理）"
$upAdapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" }
if ($upAdapters) {
    Write-Host "[警告] 检测到当前仍处于联网状态，云端可能会继续静默推送新的垃圾软件：" -ForegroundColor Yellow
    $upAdapters | Select-Object Name, InterfaceDescription, Status | Format-Table -AutoSize
    Write-Host "建议立即拔掉网线或关闭 Wi-Fi！按回车键继续（确保已断网，或决定先继续）..." -ForegroundColor Yellow
    if (-not $DryRun) { Read-Host | Out-Null }
} else {
    Write-Host "[OK] 当前未检测到活动网络连接。" -ForegroundColor Green
}

# --- 4. Scan and delete original malicious downloader ---
Write-Step "[2/6] 查找并清理原始伪装安装包（抖音直播伴侣_bl402647370.exe）"
$targetSha256 = "A216DEBACE43F80A4D28D73C4E1C8B492669F2107C6EBB2EEBCFB1AB2B3EC16D"
$searchDirs = @(
    (Join-Path $env:USERPROFILE "Downloads"),
    (Join-Path $env:USERPROFILE "Desktop")
) | Where-Object { Test-Path $_ }

$foundInstallers = @()
foreach ($d in $searchDirs) {
    Get-ChildItem -Path $d -Filter "*.exe" -File -ErrorAction SilentlyContinue | ForEach-Object {
        $matchName = ($_.Name -match "bl402647370|PCStoreSetup_officialwebsite")
        $matchHash = $false
        if ($matchName -or $_.Length -eq 5336536 -or $_.Length -eq 20141208) {
            try {
                $h = (Get-FileHash -Path $_.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
                if ($h -eq $targetSha256 -or $h -eq "FD037F23E6BF88BA88925B22EAAC0EECD960DE342B4B0E33A6E73AF3677BA443") {
                    $matchHash = $true
                }
            } catch {}
        }
        if ($matchName -or $matchHash) {
            $foundInstallers += $_.FullName
        }
    }
}

if ($foundInstallers.Count -gt 0) {
    Write-Host "[发现] 找到可疑伪装安装包：" -ForegroundColor Yellow
    $foundInstallers | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
    if (-not $DryRun -and (Ask-YesNo "是否立即永久删除上述伪装安装包？" $true)) {
        foreach ($f in $foundInstallers) {
            Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
            Write-Host "  [已删除] $f" -ForegroundColor Green
        }
    }
} else {
    Write-Host "[OK] 桌面与下载目录未发现原始伪装 exe。" -ForegroundColor Green
}

# --- 5. Record all known install paths for Step 2 ---
Write-Step "[3/6] 扫描并记录疾风应用市场及捆绑软件安装路径"
$junkRegNames = @(
    "NearGaleStore", "Deep Uninstaller", "CReduce", "AIOffice",
    "littlemark", "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip", "Ludashi"
)

$discoveredPaths = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$nearGaleDir = $null

foreach ($name in $junkRegNames) {
    foreach ($root in @("HKLM:\SOFTWARE", "HKLM:\SOFTWARE\WOW6432Node", "HKCU:\SOFTWARE")) {
        $regPath = "$root\$name"
        if (Test-Path $regPath) {
            $props = Get-ItemProperty -Path $regPath -ErrorAction SilentlyContinue
            foreach ($valName in @("Setup Path", "InstallDir", "InstallLocation", "Path")) {
                $v = $props.$valName
                if ($v -and (Test-Path $v)) {
                    [void]$discoveredPaths.Add($v.TrimEnd('\'))
                    Write-Host "  [发现注册表路径] $regPath -> $v" -ForegroundColor Yellow
                    if ($name -eq "NearGaleStore" -and -not $nearGaleDir) {
                        $nearGaleDir = $v.TrimEnd('\')
                    }
                }
            }
        }
    }
}

# Also probe common default folders for NearGaleStore
if (-not $nearGaleDir) {
    $probeDirs = @(
        "${env:ProgramFiles(x86)}\NearGaleStore",
        "$env:ProgramFiles\NearGaleStore",
        "$env:LOCALAPPDATA\NearGaleStore",
        "$env:APPDATA\NearGaleStore"
    )
    foreach ($pd in $probeDirs) {
        if (Test-Path $pd) {
            $nearGaleDir = $pd
            [void]$discoveredPaths.Add($pd)
            Write-Host "  [发现默认目录] $pd" -ForegroundColor Yellow
            break
        }
    }
}

$stateFile = Join-Path $env:ProgramData "LudashiCleaner_FoundPaths.json"
$stateObj = @{
    Timestamp      = (Get-Date).ToString("o")
    NearGaleDir    = $nearGaleDir
    DiscoveredDirs = @($discoveredPaths)
}
if (-not $DryRun) {
    $stateObj | ConvertTo-Json -Depth 4 | Set-Content -Path $stateFile -Encoding UTF8
    Write-Host "[已保存路径清单供第2步安全模式使用] $stateFile" -ForegroundColor Green
}

# --- 6. Unlock browser homepage via guardhp.exe BEFORE deleting it ---
Write-Step "[4/6] 解除 12 款浏览器主页锁定（guardhp.exe）并尝试调用内置卸载"
if ($nearGaleDir) {
    $guardHp = Join-Path $nearGaleDir "Utils\guardhp.exe"
    if (Test-Path $guardHp) {
        Write-Host "[执行] 检测到主页锁程序: $guardHp" -ForegroundColor Yellow
        if (-not $DryRun) {
            try {
                $p = Start-Process -FilePath $guardHp -ArgumentList "/UnInstallDesk /LockHomePagePath=`"$nearGaleDir`"" -PassThru -ErrorAction Stop
                if (-not $p.WaitForExit(20000)) {
                    Write-Host "  [提示] guardhp 解锁超时，强制结束..." -ForegroundColor Yellow
                    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
                } else {
                    Write-Host "  [OK] 已发送主页解锁指令（退出码: $($p.ExitCode)）。" -ForegroundColor Green
                }
            } catch {
                Write-Host "  [警告] 调用 guardhp 解锁失败: $_" -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "[提示] 未找到 Utils\guardhp.exe，将在第 3 步直接修复浏览器快捷方式与策略。" -ForegroundColor Gray
    }

    # Try calling NStoreSvc.dll DS export (official uninstall hook from PCSTORE.LDSPRJ)
    $nstoreSvc = Join-Path $nearGaleDir "lpi\NStoreSvc.dll"
    if (Test-Path $nstoreSvc) {
        Write-Host "[执行] 尝试调用守护服务卸载入口 NStoreSvc.dll,DS..." -ForegroundColor Yellow
        if (-not $DryRun) {
            try {
                $pSvc = Start-Process -FilePath "rundll32.exe" -ArgumentList "`"$nstoreSvc`",DS" -PassThru -ErrorAction Stop
                [void]$pSvc.WaitForExit(15000)
                if (-not $pSvc.HasExited) { Stop-Process -Id $pSvc.Id -Force -ErrorAction SilentlyContinue }
                Write-Host "  [OK] NStoreSvc.dll 卸载入口执行完毕。" -ForegroundColor Green
            } catch {
                Write-Host "  [提示] 调用 NStoreSvc.dll 失败（将在安全模式强删）: $_" -ForegroundColor Yellow
            }
        }
    }
} else {
    Write-Host "[提示] 未找到疾风应用市场安装目录。" -ForegroundColor Gray
}

# --- 7. Run uninstallers for NearGaleStore & silent junkware ---
Write-Step "[5/6] 扫描卸载列表并尝试静默卸载已知捆绑垃圾软件"
$autoUninstallPatterns = @(
    "NearGaleStore", "疾风应用市场", "疾风软件市场",
    "Deep Uninstaller", "CReduce", "C盘瘦身大师",
    "AIOffice", "大师AI办公", "littlemark", "小小书签",
    "TabFlow", "ProZip", "Pro解压缩",
    "WinClean", "Windows清理优化", "WinBoost", "Win系统性能优化",
    "SuperClip", "超级剪切板"
)

$optionalPatterns = @(
    @{ Name = "鲁大师 (Ludashi)"; Pattern = "^鲁大师|Ludashi" },
    @{ Name = "千问电脑版 (Qianwen)"; Pattern = "千问|Qianwen|\{FB65B538-F812-49D2-9DD8-FFB5082D4544\}_is1" },
    @{ Name = "豆包 (Doubao)"; Pattern = "豆包|Doubao" },
    @{ Name = "优酷客户端 (Youku)"; Pattern = "优酷|Youku" },
    @{ Name = "醒图 (retouchpro)"; Pattern = "醒图|retouchpro" }
)

$uninstRoots = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$allApps = Get-ItemProperty $uninstRoots -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -or $_.PSChildName }

function Invoke-UninstallEntry($app) {
    $cmd = if ($app.QuietUninstallString) { $app.QuietUninstallString } else { $app.UninstallString }
    if (-not $cmd) { return }
    Write-Host "  [卸载] $($app.DisplayName) ($($app.PSChildName))" -ForegroundColor Yellow
    Write-Host "         命令: $cmd" -ForegroundColor Gray
    if ($DryRun) { return }

    # Handle MsiExec uninstall strings directly
    if ($cmd -match '(?i)msiexec(\.exe)?\s+.*(\{[0-9A-Fa-f-]+\})') {
        $guid = $matches[2]
        $msiExe = Join-Path $env:SystemRoot "System32\msiexec.exe"
        try {
            $proc = Start-Process -FilePath $msiExe -ArgumentList "/X$guid /qn /norestart" -PassThru -ErrorAction Stop
            if (-not $proc.WaitForExit(35000)) {
                Write-Host "         [提示] MSI 卸载超过 35 秒未自动退出，留待第 2 步清理。" -ForegroundColor Yellow
            } else {
                Write-Host "         [OK] MSI 卸载已退出（代码 $($proc.ExitCode)）。" -ForegroundColor Green
            }
        } catch {
            Write-Host "         [提示] MSI 卸载失败，留待第 2 步强清: $_" -ForegroundColor Yellow
        }
        return
    }

    # Parse exe and args safely
    $exe = $null; $argsStr = ""
    if ($cmd.Trim().StartsWith('"')) {
        if ($cmd.Trim() -match '^"([^"]+)"\s*(.*)$') {
            $exe = $matches[1]; $argsStr = $matches[2]
        }
    } else {
        $parts = $cmd.Trim().Split(" ", 2)
        $exe = $parts[0]
        if ($parts.Count -gt 1) { $argsStr = $parts[1] }
    }
    if ($exe -and -not (Test-Path $exe)) {
        $resolved = Get-Command $exe -ErrorAction SilentlyContinue
        if ($resolved) { $exe = $resolved.Source }
    }
    if ($exe -and (Test-Path $exe)) {
        if ($argsStr -notmatch "/S|/s|/VERYSILENT|/silent") {
            $argsStr = ($argsStr + " /S").Trim()
        }
        try {
            $proc = if ([string]::IsNullOrWhiteSpace($argsStr)) {
                Start-Process -FilePath $exe -PassThru -ErrorAction Stop
            } else {
                Start-Process -FilePath $exe -ArgumentList $argsStr -PassThru -ErrorAction Stop
            }
            if (-not $proc.WaitForExit(35000)) {
                Write-Host "         [提示] 卸载器超过 35 秒未自动退出（可能弹出挽留窗口），跳过并留待第 2 步安全模式强清。" -ForegroundColor Yellow
            } else {
                Write-Host "         [OK] 卸载器已退出（代码 $($proc.ExitCode)）。" -ForegroundColor Green
            }
        } catch {
            Write-Host "         [提示] 无法运行卸载器，留待第 2 步强清: $_" -ForegroundColor Yellow
        }
    }
}

$autoRegex = ($autoUninstallPatterns | ForEach-Object { [regex]::Escape($_) }) -join "|"
$matchedAuto = $allApps | Where-Object { ($_.DisplayName -match $autoRegex) -or ($_.PSChildName -match $autoRegex) }
if ($matchedAuto) {
    Write-Host "检测到以下垃圾/捆绑软件（将尝试调用其自带卸载程序）：" -ForegroundColor Yellow
    $matchedAuto | Select-Object DisplayName, DisplayVersion, Publisher | Format-Table -AutoSize
    foreach ($a in $matchedAuto) { Invoke-UninstallEntry $a }
} else {
    Write-Host "[提示] 卸载列表中未发现上述 10 款捆绑软件（注：Pro解压缩/C盘瘦身大师可能带 --nounist 隐藏卸载项，第 2 步仍会按路径深清）。" -ForegroundColor Gray
}

# Check optional promoted apps (ask user before uninstalling)
foreach ($opt in $optionalPatterns) {
    $hits = $allApps | Where-Object { ($_.DisplayName -match $opt.Pattern) -or ($_.PSChildName -match $opt.Pattern) }
    if ($hits) {
        Write-Host "`n[可选清理] 检测到推广列表中的软件: $($opt.Name)" -ForegroundColor Cyan
        $hits | Select-Object DisplayName, InstallDate, Publisher | Format-Table -AutoSize
        if (-not $DryRun -and (Ask-YesNo "这可能是本次捆绑装入的，是否要卸载 $($opt.Name)？" $false)) {
            foreach ($h in $hits) { Invoke-UninstallEntry $h }
        }
    }
}

# --- 8. Configure Safe Mode boot for Step 2 ---
Write-Step "[6/6] 配置重启进入 Windows 安全模式（准备执行第 2 步彻底清理）"
Write-Host "由于疾风应用市场加载了内核级自保护驱动 (GHallProtect*.sys) 和后台复活服务，" -ForegroundColor White
Write-Host "强烈建议重启进入【安全模式】，再运行 02_Run_SafeMode_DeepClean.bat 进行无阻断清扫。" -ForegroundColor White

# Check BitLocker status before touching bcdedit
$bitlockerActive = $false
try {
    $bde = manage-bde -status C: 2>$null | Out-String
    if ($bde -match "Protection On|保护已开启|已加密|Percentage Encrypted:\s*[1-9]") {
        $bitlockerActive = $true
    }
} catch {}

if ($bitlockerActive) {
    Write-Host "`n[重要提醒] 检测到 C 盘可能开启了 BitLocker 设备加密！" -ForegroundColor Red
    Write-Host "使用 bcdedit 切换安全模式通常不会触发恢复密钥，但部分品牌笔记本在安全模式下可能要求输入 48 位 BitLocker 恢复密钥。" -ForegroundColor Yellow
    Write-Host "请先确认你已保存 Microsoft 账号中的恢复密钥（https://account.microsoft.com/devices/recoverykey），或改用【Shift+重启】手动进安全模式。" -ForegroundColor Yellow
}

if (-not $DryRun) {
    if (Ask-YesNo "`n是否设置下次开机自动进入【安全模式】？" $true) {
        $res = bcdedit /set "{current}" safeboot minimal 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "[OK] 已设置为下次开机进入安全模式。" -ForegroundColor Green
            Write-Host "提示：进入安全模式后，请直接双击运行 02_Run_SafeMode_DeepClean.bat，该脚本会自动清除残留并恢复正常开机。" -ForegroundColor Cyan
            if (Ask-YesNo "是否立即重启电脑进入安全模式？" $false) {
                Stop-Transcript | Out-Null
                shutdown.exe /r /t 5 /c "正在重启进入安全模式以执行第 2 步清理..."
                exit 0
            } else {
                Write-Host "请保存手头工作后手动重启电脑，重启后即自动进入安全模式。" -ForegroundColor Yellow
            }
        } else {
            Write-Host "[警告] bcdedit 设置失败: $res" -ForegroundColor Red
            Write-Host "请改为手动进入安全模式：按住 Shift 键点击【开始 -> 电源 -> 重启】-> 疑难解答 -> 高级选项 -> 启动设置 -> 重启后按 4。" -ForegroundColor Yellow
        }
    } else {
        Write-Host "未修改启动配置。你可以稍后按住 Shift + 重启 手动进入安全模式，再运行第 2 步脚本。" -ForegroundColor Yellow
    }
}

Stop-Transcript | Out-Null
Write-Host "`n第 1 步执行完毕！日志已保存至: $logFile" -ForegroundColor Green
