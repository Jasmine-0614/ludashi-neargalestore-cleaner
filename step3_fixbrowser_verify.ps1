<#
.SYNOPSIS
    Stage 3 (Normal Mode): Repair hijacked browser shortcuts, group policies, and
    IE/Edge/Chrome homepage locks; enable Defender PUA protection; and run a full
    cleanliness verification audit.
.PARAMETER DryRun
    Preview detected browser hijacks and residuals without making changes.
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
    Write-Host "[错误] 请右键以【管理员身份运行】本脚本，或双击 03_Run_FixBrowser_Verify.bat 启动。" -ForegroundColor Red
    exit 1
}

# --- 2. Logging ---
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = Join-Path $env:USERPROFILE "Desktop\LudashiCleaner_Step3_$timestamp.log"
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
Write-Host "  浏览器主页修复与系统彻底干净度体检 - 第 3 步（正常模式）" -ForegroundColor Yellow
if ($DryRun) { Write-Host "  [预览模式 DryRun：仅检测不执行修改]" -ForegroundColor Magenta }
Write-Host "  日志文件: $logFile" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Yellow

$hijackUrlRegex = "hao\.360\.cn|ludashi\.com|url_pid=|ls=n[0-9a-f]{8,}"

# --- 3. Repair hijacked browser shortcuts (.lnk) ---
Write-Step "[1/5] 检查并修复被劫持的浏览器快捷方式（桌面 / 开始菜单 / 任务栏）"
$browserExeRegex = "(chrome|msedge|firefox|360se|360chrome|360chromex|2345explorer|qqbrowser|sogouexplorer|liebao|quark|ucbrowser|iexplore)\.exe$"
$lnkLocations = @(
    (Join-Path $env:USERPROFILE "Desktop"),
    (Join-Path $env:PUBLIC "Desktop"),
    (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"),
    (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs"),
    (Join-Path $env:APPDATA "Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar")
) | Where-Object { Test-Path $_ }

$wsh = New-Object -ComObject WScript.Shell
$fixedLnk = 0
foreach ($dir in $lnkLocations) {
    Get-ChildItem -Path $dir -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $sc = $wsh.CreateShortcut($_.FullName)
            if ($sc.TargetPath -match $browserExeRegex -and $sc.Arguments -match $hijackUrlRegex) {
                $fixedLnk++
                Write-Host "  [发现被劫持快捷方式] $($_.FullName)" -ForegroundColor Yellow
                Write-Host "    原参数: $($sc.Arguments)" -ForegroundColor Red
                if (-not $DryRun) {
                    # Strip hijacked URL tokens while preserving legitimate flags like --profile-directory
                    $cleanedArgs = ($sc.Arguments -replace '"?https?://[^\s"]*?(hao\.360\.cn|ludashi\.com)[^\s"]*"?', '').Trim()
                    $sc.Arguments = $cleanedArgs
                    $sc.Save()
                    Write-Host "    -> 已修复参数为: '$cleanedArgs'" -ForegroundColor Green
                }
            }
        } catch {}
    }
}
if ($fixedLnk -eq 0) { Write-Host "  [OK] 未发现被追加恶意主页网址的浏览器快捷方式。" -ForegroundColor Green }

# --- 4. Clean hijacked Browser Policies & IE Start Page ---
Write-Step "[2/5] 检查并清除强制锁定主页的浏览器组策略与 IE 首页"
$policyKeys = @(
    "HKLM:\SOFTWARE\Policies\Google\Chrome",
    "HKCU:\SOFTWARE\Policies\Google\Chrome",
    "HKLM:\SOFTWARE\Policies\Microsoft\Edge",
    "HKCU:\SOFTWARE\Policies\Microsoft\Edge",
    "HKLM:\SOFTWARE\Policies\Google\Chrome\RestoreOnStartupURLs",
    "HKCU:\SOFTWARE\Policies\Google\Chrome\RestoreOnStartupURLs",
    "HKLM:\SOFTWARE\Policies\Microsoft\Edge\RestoreOnStartupURLs",
    "HKCU:\SOFTWARE\Policies\Microsoft\Edge\RestoreOnStartupURLs"
)

$policyHits = 0
foreach ($pk in $policyKeys) {
    if (-not (Test-Path $pk)) { continue }
    $item = Get-Item -Path $pk -ErrorAction SilentlyContinue
    foreach ($vn in $item.GetValueNames()) {
        $vd = "$($item.GetValue($vn))"
        if ($vd -match $hijackUrlRegex) {
            $policyHits++
            Write-Host "  [发现恶意浏览器策略] $pk -> $vn = $vd" -ForegroundColor Yellow
            if (-not $DryRun) {
                Remove-ItemProperty -Path $pk -Name $vn -Force -ErrorAction SilentlyContinue
                Write-Host "    -> 已删除恶意策略值" -ForegroundColor Green
            }
        }
    }
}

# Check IE Start Page
$ieKey = "HKCU:\Software\Microsoft\Internet Explorer\Main"
if (Test-Path $ieKey) {
    $sp = "$((Get-ItemProperty -Path $ieKey -Name 'Start Page' -ErrorAction SilentlyContinue).'Start Page')"
    if ($sp -match $hijackUrlRegex) {
        $policyHits++
        Write-Host "  [发现 IE 主页被篡改] $sp" -ForegroundColor Yellow
        if (-not $DryRun) {
            Set-ItemProperty -Path $ieKey -Name "Start Page" -Value "about:blank" -ErrorAction SilentlyContinue
            Write-Host "    -> 已重置为 about:blank" -ForegroundColor Green
        }
    }
}
if ($policyHits -eq 0) { Write-Host "  [OK] 未发现强制锁定 hao.360.cn 的浏览器组策略。" -ForegroundColor Green }

# --- 5. Audit Chrome / Edge Preferences & hosts file ---
Write-Step "[3/5] 审计 Chrome / Edge 配置文件与系统 hosts 文件"
$profileFiles = @()
foreach ($ud in @(
    (Join-Path $env:LOCALAPPDATA "Google\Chrome\User Data"),
    (Join-Path $env:LOCALAPPDATA "Microsoft\Edge\User Data")
)) {
    if (Test-Path $ud) {
        $profileFiles += Get-ChildItem -Path $ud -Filter "Preferences" -Recurse -Depth 2 -ErrorAction SilentlyContinue
    }
}

$prefWarn = 0
foreach ($pf in $profileFiles) {
    try {
        $txt = Get-Content -Path $pf.FullName -Raw -ErrorAction Stop
        if ($txt -match "hao\.360\.cn") {
            $prefWarn++
            Write-Host "  [注意] 浏览器配置中仍包含 hao.360.cn: $($pf.FullName)" -ForegroundColor Yellow
        }
    } catch {}
}
if ($prefWarn -gt 0) {
    Write-Host "  -> 建议打开对应浏览器的【设置 -> 启动时 / 外观 -> 主页】手动将其改回新标签页，并检查书签栏是否有陌生导航书签。" -ForegroundColor Cyan
} else {
    Write-Host "  [OK] Chrome/Edge 主配置中未检测到 hao.360.cn 残留。" -ForegroundColor Green
}

$hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
if (Test-Path $hostsPath) {
    $badHosts = Select-String -Path $hostsPath -Pattern "ludashi|360\.cn|douyin" -ErrorAction SilentlyContinue | Where-Object { $_.Line -notmatch '^\s*#' }
    if ($badHosts) {
        Write-Host "  [注意] hosts 文件中发现相关条目，请人工核查 $hostsPath ：" -ForegroundColor Yellow
        $badHosts | ForEach-Object { Write-Host "    Line $($_.LineNumber): $($_.Line)" -ForegroundColor Yellow }
    } else {
        Write-Host "  [OK] hosts 文件未发现异常劫持条目。" -ForegroundColor Green
    }
}

# --- 6. Enable Windows Defender PUA Protection ---
Write-Step "[4/5] 安全加固（开启 Defender 潜在不受欢迎应用 PUA 拦截）"
if (-not $DryRun) {
    if (Ask-YesNo "是否开启 Windows Defender 的 PUA（流氓捆绑软件）阻止功能？" $true) {
        try {
            Set-MpPreference -PUAProtection Enabled -ErrorAction Stop
            Write-Host "  [OK] 已开启 Windows Defender PUA 保护。" -ForegroundColor Green
        } catch {
            Write-Host "  [提示] 未能修改 Defender 配置（若你已安装火绒等第三方安全软件，此提示属正常现象）。" -ForegroundColor Gray
        }
    }
}

# --- 7. Clean any Scheduled Tasks left over from Safe Mode & run Final Audit ---
Write-Step "[5/5] 补清残余计划任务并输出全系统最终体检报告"
$auditRegex = "NearGale|NStoreSvc|GHallProtect|Ghall\.exe|Gt\.exe|/autorun --from=task|guardhp|hp_edge_assist|store_dist|DeepUninstaller|CReduce|AIOffice|littlemark|TabFlow|ProZip|WinClean|WinBoost|SuperClip"

# Remove any leftover scheduled tasks now that Task Scheduler service is running in Normal Mode
$leftoverTasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
    ((($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join " ") -match $auditRegex) -or
    ($_.TaskName -match "NearGale|NStore|Jifeng|GHall")
})
if ($leftoverTasks.Count -gt 0) {
    foreach ($lt in $leftoverTasks) {
        Write-Host "  [补清残留计划任务] $($lt.TaskPath)$($lt.TaskName)" -ForegroundColor Yellow
        if (-not $DryRun) {
            Unregister-ScheduledTask -TaskName $lt.TaskName -TaskPath $lt.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
            Write-Host "    -> 已删除" -ForegroundColor Green
        }
    }
}

$issues = 0

# Check 1: Processes
$remProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    ($_.ProcessName -match "^(Ghall|Gt|guardhp|hp_edge_assist|store_dist_helper_x64|DeepUninstaller|CReduce|AIOffice|littlemarkTray|TabFlow|ProZip|WinClean|WinBoost|SuperClip)$")
}
if ($remProcs) {
    $issues++
    Write-Host "  [WARN] 仍有残留进程运行: $($remProcs.ProcessName -join ', ')" -ForegroundColor Red
} else {
    Write-Host "  [PASS] 进程检查：未发现疾风/捆绑软件进程" -ForegroundColor Green
}

# Check 2: Services / Drivers
$remSvcs = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\*" -ErrorAction SilentlyContinue | Where-Object {
    $sd = (Get-ItemProperty "$($_.PSPath)\Parameters" -ErrorAction SilentlyContinue).ServiceDll
    ("$($_.ImagePath) $sd $($_.DisplayName) $($_.Description)" -match "GHallProtect|NStoreSvc|NearGale|general protect service|genral protect service") -or
    ($_.PSChildName -in @("GHallProtect", "GHallProtectWin7"))
}
if ($remSvcs) {
    $issues++
    Write-Host "  [WARN] 仍有残留服务/驱动: $($remSvcs.PSChildName -join ', ')" -ForegroundColor Red
} else {
    Write-Host "  [PASS] 服务与驱动检查：内核自保护驱动与复活服务已清除" -ForegroundColor Green
}

# Check 3: Scheduled Tasks
$remTasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
    (($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join " ") -match $auditRegex
}
if ($remTasks) {
    $issues++
    Write-Host "  [WARN] 仍有残留计划任务: $($remTasks.TaskName -join ', ')" -ForegroundColor Red
} else {
    Write-Host "  [PASS] 计划任务检查：无恶意自启任务" -ForegroundColor Green
}

# Check 4: Registry core keys
$remReg = @()
foreach ($n in @("NearGaleStore", "ComMaster", "CommonDown", "Deep Uninstaller", "CReduce", "AIOffice", "littlemark", "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip")) {
    foreach ($r in @("HKLM:\SOFTWARE\$n", "HKLM:\SOFTWARE\WOW6432Node\$n", "HKCU:\SOFTWARE\$n")) {
        if (Test-Path $r) { $remReg += $r }
    }
}
if ($remReg.Count -gt 0) {
    $issues++
    Write-Host "  [WARN] 仍有残留注册表项: $($remReg -join ', ')" -ForegroundColor Red
} else {
    Write-Host "  [PASS] 注册表检查：核心及 9 款隐藏捆绑注册表项已清空" -ForegroundColor Green
}

# Check 5: Safeboot flag cleanly removed
$bcdTxt = (bcdedit /enum "{current}" 2>$null | Out-String)
if ($bcdTxt -match "safeboot") {
    $issues++
    Write-Host "  [WARN] bcdedit 中仍存在 safeboot 项，正在为你清除..." -ForegroundColor Red
    if (-not $DryRun) { bcdedit /deletevalue "{current}" safeboot 2>$null | Out-Null }
} else {
    Write-Host "  [PASS] 启动项检查：已处于正常启动模式" -ForegroundColor Green
}

Write-Host "`n------------------------------------------------------------" -ForegroundColor Cyan
if ($issues -eq 0) {
    Write-Host "  [结论] 全部 5 项核心体检通过！现在可以放心恢复网络连接。" -ForegroundColor Green
    Write-Host "  如需正版抖音直播伴侣，请仅从官网下载：https://streamingtool.douyin.com" -ForegroundColor Cyan
} else {
    Write-Host "  [结论] 检测到 $issues 项残留，建议重新运行第 2 步（安全模式）或查看日志排查。" -ForegroundColor Yellow
}
Write-Host "------------------------------------------------------------" -ForegroundColor Cyan

if (-not $DryRun -and (Ask-YesNo "`n是否现在触发一次 Windows Defender 脱机全盘扫描（会立即重启扫描约 5-15 分钟，可选）？" $false)) {
    try {
        Start-MpWDOScan -ErrorAction Stop
    } catch {
        Write-Host "[提示] 无法启动 Defender 脱机扫描（可改用火绒或 Defender 手动快速扫描）: $_" -ForegroundColor Yellow
    }
}

Stop-Transcript | Out-Null
Write-Host "`n第 3 步执行完毕！日志已保存至: $logFile" -ForegroundColor Green
