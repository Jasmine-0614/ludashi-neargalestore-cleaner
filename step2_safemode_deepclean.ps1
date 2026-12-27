<#
.SYNOPSIS
    Stage 2 (Safe Mode): Deep-clean NearGaleStore kernel drivers, Svchost resurrector
    service, Explorer DLL injection, scheduled tasks, hidden junkware folders,
    registry artifacts, and restore Normal Windows Boot.
.PARAMETER DryRun
    Preview everything that would be removed without deleting anything.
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
    Write-Host "[错误] 请右键以【管理员身份运行】本脚本，或双击 02_Run_SafeMode_DeepClean.bat 启动。" -ForegroundColor Red
    exit 1
}

# --- 2. Logging ---
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = Join-Path $env:USERPROFILE "Desktop\LudashiCleaner_Step2_$timestamp.log"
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

# Strict path safety guard: NEVER delete drive roots or Windows/User system roots
function Test-SafeDeletePath([string]$PathToCheck) {
    if ([string]::IsNullOrWhiteSpace($PathToCheck)) { return $false }
    try {
        $full = [System.IO.Path]::GetFullPath($PathToCheck).TrimEnd('\')
    } catch {
        return $false
    }
    if ($full.Length -lt 6) { return $false } # e.g. C:\ or C:\ab

    $forbidden = @(
        $env:SystemDrive,
        $env:SystemRoot,
        "$env:SystemRoot\System32",
        "$env:SystemRoot\SysWOW64",
        $env:ProgramFiles,
        ${env:ProgramFiles(x86)},
        $env:ProgramData,
        $env:USERPROFILE,
        $env:APPDATA,
        $env:LOCALAPPDATA,
        "$env:SystemDrive\Users",
        (Join-Path $env:USERPROFILE "Desktop"),
        (Join-Path $env:USERPROFILE "Documents"),
        (Join-Path $env:USERPROFILE "Downloads")
    ) | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\').ToLower() }

    if ($forbidden -contains $full.ToLower()) { return $false }
    if ($full -match '^[A-Za-z]:\\Windows(\\|$)') { return $false }

    # Require at least 2 path segments below drive root (e.g., C:\Folder\Sub or explicit known top-level name)
    $leaf = Split-Path -Path $full -Leaf
    $allowedLeafRegex = '^(NearGaleStore|NStore|Ludashi|LdsLite|Deep Uninstaller|DeepUninstaller|CReduce|AIOffice|littlemark|TabFlow|ProZip|WinClean|WinBoost|SuperClip|ComMaster|CommonDown)$'
    if ($leaf -match $allowedLeafRegex) { return $true }

    # Also allow subdirectories inside one of the known folders
    if ($full -match '\\(NearGaleStore|NStore|Ludashi|Deep Uninstaller|CReduce|AIOffice|littlemark|TabFlow|ProZip|WinClean|WinBoost|SuperClip)(\\|$)') {
        return $true
    }
    return $false
}

function Remove-DirForce([string]$dirPath) {
    if (-not (Test-Path -LiteralPath $dirPath)) { return }
    if (-not (Test-SafeDeletePath $dirPath)) {
        Write-Host "  [安全保护拦截] 拒绝删除高风险路径: $dirPath" -ForegroundColor Red
        return
    }
    if ($DryRun) {
        Write-Host "  [DryRun 将删除目录] $dirPath" -ForegroundColor Magenta
        return
    }
    try {
        Remove-Item -LiteralPath $dirPath -Recurse -Force -ErrorAction Stop
        Write-Host "  [已删除目录] $dirPath" -ForegroundColor Green
    } catch {
        Write-Host "  [重试] 尝试重置权限后删除: $dirPath" -ForegroundColor Yellow
        takeown.exe /F "$dirPath" /R /D Y 2>$null | Out-Null
        icacls.exe "$dirPath" /grant "*S-1-5-32-544:(OI)(CI)F" /T /C /Q 2>$null | Out-Null
        Remove-Item -LiteralPath $dirPath -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $dirPath) {
            Write-Host "  [残留警告] 仍有文件被占用，请重启后手动删除: $dirPath" -ForegroundColor Red
        } else {
            Write-Host "  [已删除目录] $dirPath" -ForegroundColor Green
        }
    }
}

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "  鲁大师/疾风应用市场 深度清除工具 - 第 2 步（安全模式）" -ForegroundColor Yellow
if ($DryRun) { Write-Host "  [预览模式 DryRun：仅检测不执行修改]" -ForegroundColor Magenta }
Write-Host "  日志文件: $logFile" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Yellow

# --- 3. Verify Safe Mode ---
$bootState = (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).BootupState
$inSafeMode = ($env:SAFEBOOT_OPTION) -or ($bootState -match "Fail-safe")
if ($inSafeMode) {
    Write-Host "[OK] 确认当前处于 Windows 安全模式 ($bootState)，内核自保护驱动未生效。" -ForegroundColor Green
} else {
    Write-Host "[警告] 当前并非安全模式 ($bootState)！" -ForegroundColor Red
    Write-Host "在正常模式下，GHallProtect*.sys 内核驱动和 NStoreSvc.dll 可能会拦截删除或复活进程。" -ForegroundColor Yellow
    if (-not (Ask-YesNo "是否仍要强行在当前模式下继续执行？" $false)) {
        Write-Host "已取消。请先运行 01_Run_PreClean_SafeMode.bat 进入安全模式。" -ForegroundColor Yellow
        Stop-Transcript | Out-Null
        exit 0
    }
}

# Ask whether to also purge Ludashi (鲁大师)
$cleanLudashi = Ask-YesNo "`n本次分析证实该下载器会云端捆绑【鲁大师】。是否一并彻底清除鲁大师本体？" $true

# --- 4. Kill residual processes & reload explorer.exe ---
Write-Step "[1/7] 终止所有残留进程并卸载 explorer.exe 中的注入 DLL"
$procs = @(
    "Ghall", "Gt", "guardhp", "hp_edge_assist", "EdgeWeb", "DumpUper", "update",
    "store_dist_helper_x64", "ComputerZ12_helper_x64", "dll_loader",
    "DeepUninstaller", "CReduce", "AIOffice", "littlemarkTray",
    "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip"
)
if ($cleanLudashi) {
    $procs += @("ComputerZ_CN", "ComputerZTray", "LdsLite", "ComputerZService")
}

$killedAny = $false
foreach ($p in $procs) {
    $running = Get-Process -Name $p -ErrorAction SilentlyContinue
    if ($running) {
        $killedAny = $true
        if ($DryRun) {
            Write-Host "  [DryRun 将终止进程] $p (PID: $($running.Id -join ','))" -ForegroundColor Magenta
        } else {
            Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
            Write-Host "  [已终止进程] $p" -ForegroundColor Green
        }
    }
}
if (-not $killedAny) { Write-Host "  [OK] 未发现活跃的恶意/捆绑进程。" -ForegroundColor Green }

# Restart explorer.exe to unload store_dist_x64.dll if injected
if (-not $DryRun) {
    Write-Host "  [执行] 重启 explorer.exe 以卸载可能注入的 store_dist_x64.dll..." -ForegroundColor Yellow
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process explorer.exe
    }
}

# --- 5. Stop & delete kernel drivers and Svchost resurrector services ---
Write-Step "[2/7] 清除内核级自保护驱动 (GHallProtect) 与 Svchost 复活服务 (NStoreSvc)"
$deletedSvcNames = @()
$svcRoot = "HKLM:\SYSTEM\CurrentControlSet\Services"

Get-ChildItem -Path $svcRoot -ErrorAction SilentlyContinue | ForEach-Object {
    $svcName = $_.PSChildName
    $props = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
    $imgPath = "$($props.ImagePath)"
    $disp = "$($props.DisplayName)"
    $desc = "$($props.Description)"
    $paramPath = Join-Path $_.PSPath "Parameters"
    $svcDll = if (Test-Path $paramPath) { "$((Get-ItemProperty -Path $paramPath -ErrorAction SilentlyContinue).ServiceDll)" } else { "" }

    $isHit = $false
    $reason = ""

    if ($imgPath -match "GHallProtect|GhallProtectEx|NearGaleStore|NStore") {
        $isHit = $true; $reason = "ImagePath=$imgPath"
    } elseif ($svcDll -match "NStoreSvc\.dll|NearGaleStore") {
        $isHit = $true; $reason = "ServiceDll=$svcDll"
    } elseif (($disp -match "general protect service|genral protect service|鲁大师硬件防护|NearGale|疾风应用") -or
              ($desc -match "general protect service|genral protect service|鲁大师硬件防护")) {
        $isHit = $true; $reason = "Display/Desc=$disp / $desc"
    } elseif ($svcName -in @("GHallProtect", "GHallProtectWin7")) {
        $isHit = $true; $reason = "Known driver service name"
    } elseif ($cleanLudashi -and ($imgPath -match "\\Ludashi\\|ComputerZ|LdsLite" -or $svcDll -match "\\Ludashi\\|LdsSvc")) {
        $isHit = $true; $reason = "Ludashi service ($imgPath $svcDll)"
    }

    if ($isHit) {
        Write-Host "  [命中服务/驱动] $svcName ($reason)" -ForegroundColor Yellow
        $deletedSvcNames += $svcName
        if (-not $DryRun) {
            sc.exe stop "$svcName" 2>$null | Out-Null
            Start-Sleep -Milliseconds 300
            sc.exe delete "$svcName" 2>$null | Out-Null
            if (Test-Path $_.PSPath) {
                Remove-Item -Path $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
            }
            Write-Host "    -> 已停止并删除服务: $svcName" -ForegroundColor Green
        }
    }
}

# Clean deleted service names from SvcHost\netsvcs multi-string value (preserve all Windows services!)
if ($deletedSvcNames.Count -gt 0) {
    $svcHostKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SvcHost"
    $netsvcs = (Get-ItemProperty -Path $svcHostKey -Name "netsvcs" -ErrorAction SilentlyContinue).netsvcs
    if ($netsvcs) {
        $filtered = @($netsvcs | Where-Object { $deletedSvcNames -notcontains $_ })
        if ($filtered.Count -lt $netsvcs.Count) {
            if ($DryRun) {
                Write-Host "  [DryRun 将从 SvcHost\netsvcs 移除]: $($deletedSvcNames -join ', ')" -ForegroundColor Magenta
            } else {
                Set-ItemProperty -Path $svcHostKey -Name "netsvcs" -Value ([string[]]$filtered) -ErrorAction SilentlyContinue
                Write-Host "  [OK] 已从 SvcHost\netsvcs 清理残余服务名。" -ForegroundColor Green
            }
        }
    }
} else {
    Write-Host "  [OK] 未发现残留的恶意驱动或守护服务。" -ForegroundColor Green
}

# Clean copied .sys driver files in System32\drivers
$sysDir = Join-Path $env:SystemRoot "System32\drivers"
Get-ChildItem -Path $sysDir -Filter "*GHallProtect*.sys" -ErrorAction SilentlyContinue | ForEach-Object {
    if ($DryRun) {
        Write-Host "  [DryRun 将删除驱动文件] $($_.FullName)" -ForegroundColor Magenta
    } else {
        Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
        Write-Host "  [已删除驱动文件] $($_.FullName)" -ForegroundColor Green
    }
}

# --- 6. Remove Scheduled Tasks ---
Write-Step "[3/7] 清除恶意计划任务（含 Gt.exe /autorun --from=task 等）"
$taskPattern = "NearGale|NStore|Gt\.exe|Ghall\.exe|/autorun --from=task|guardhp|DeepUninstaller|CReduce|AIOffice|littlemark|TabFlow|ProZip|WinClean|WinBoost|SuperClip"
if ($cleanLudashi) { $taskPattern += "|Ludashi|ComputerZ" }

$badTasks = @()
try {
    $badTasks = @(Get-ScheduledTask -ErrorAction Stop | Where-Object {
        $actText = ($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join " "
        ($actText -match $taskPattern) -or ($_.TaskName -match "NearGale|NStore|Jifeng|GHall") -or ($cleanLudashi -and $_.TaskName -match "Ludashi|ComputerZ")
    })
    if ($badTasks.Count -gt 0) {
        foreach ($t in $badTasks) {
            Write-Host "  [命中计划任务] $($t.TaskPath)$($t.TaskName)" -ForegroundColor Yellow
            if (-not $DryRun) {
                Unregister-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
                Write-Host "    -> 已删除计划任务" -ForegroundColor Green
            }
        }
    } else {
        Write-Host "  [OK] 未发现残留恶意计划任务。" -ForegroundColor Green
    }
} catch {
    Write-Host "  [提示] 安全模式下计划任务服务默认未启动（属正常现象）；程序文件将被本步删除，第 3 步回到正常模式后会自动清空残留计划任务。" -ForegroundColor Yellow
}

# --- 7. Clean Run / RunOnce startup registry entries ---
Write-Step "[4/7] 清除注册表开机启动项 (Run / RunOnce)"
$runKeys = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce"
)

$runRemoved = 0
foreach ($rk in $runKeys) {
    if (-not (Test-Path $rk)) { continue }
    $item = Get-Item -Path $rk -ErrorAction SilentlyContinue
    foreach ($valName in $item.GetValueNames()) {
        $valData = "$($item.GetValue($valName))"
        if (($valName -match $taskPattern) -or ($valData -match $taskPattern)) {
            $runRemoved++
            Write-Host "  [命中启动项] $rk -> $valName = $valData" -ForegroundColor Yellow
            if (-not $DryRun) {
                Remove-ItemProperty -Path $rk -Name $valName -Force -ErrorAction SilentlyContinue
                Write-Host "    -> 已移除启动项" -ForegroundColor Green
            }
        }
    }
}
if ($runRemoved -eq 0) { Write-Host "  [OK] 未发现残留恶意注册表启动项。" -ForegroundColor Green }

# --- 8. Delete hidden install folders, temp payloads & shortcuts ---
Write-Step "[5/7] 清除隐藏安装目录、临时释放文件与恶意快捷方式"
$regTargetNames = @(
    "NearGaleStore", "ComMaster", "CommonDown",
    "Deep Uninstaller", "CReduce", "AIOffice", "littlemark",
    "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip"
)
if ($cleanLudashi) { $regTargetNames += @("Ludashi", "LdsLite") }

$dirsToDelete = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

# Load paths recorded by Step 1
$stateFile = Join-Path $env:ProgramData "LudashiCleaner_FoundPaths.json"
if (Test-Path $stateFile) {
    try {
        $st = Get-Content -Path $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($d in $st.DiscoveredDirs) {
            if ($d -and ($cleanLudashi -or ($d -notmatch "\\(Ludashi|LdsLite)(\\|$)"))) {
                [void]$dirsToDelete.Add($d)
            }
        }
    } catch {}
}

# Read current Setup Path / InstallLocation from registry
foreach ($name in $regTargetNames) {
    foreach ($root in @("HKLM:\SOFTWARE", "HKLM:\SOFTWARE\WOW6432Node", "HKCU:\SOFTWARE",
                        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
                        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
                        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall")) {
        $p = "$root\$name"
        if (Test-Path $p) {
            $props = Get-ItemProperty -Path $p -ErrorAction SilentlyContinue
            foreach ($vn in @("Setup Path", "InstallLocation", "InstallDir")) {
                $val = $props.$vn
                if ($val -and (Test-Path $val)) { [void]$dirsToDelete.Add($val.TrimEnd('\')) }
            }
        }
    }
}

# Probe well-known directories
$baseDirs = @("${env:ProgramFiles(x86)}", "$env:ProgramFiles", "$env:APPDATA", "$env:LOCALAPPDATA", "$env:ProgramData") | Where-Object { $_ -and (Test-Path $_) }
$folderNames = @("NearGaleStore", "NStore", "Deep Uninstaller", "CReduce", "AIOffice", "littlemark", "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip")
if ($cleanLudashi) { $folderNames += @("Ludashi", "LdsLite") }

foreach ($b in $baseDirs) {
    foreach ($fn in $folderNames) {
        $cand = Join-Path $b $fn
        if (Test-Path $cand) { [void]$dirsToDelete.Add($cand) }
    }
}

foreach ($dir in $dirsToDelete) {
    Remove-DirForce $dir
}

# Clean temp droppers in C:\.temp and %TEMP%
$tempDropperPatterns = @(
    "LogicBase.dll", "PCStoreSetup_*.dll", "PCStoreSetup_*.exe",
    "DeepUninstallerSetup*.dll", "CReduceSetup.dll", "AIOfficeSetup*.dll",
    "littlemark_*.dll", "TabFlowSetup*.dll", "prozippaire*.dll",
    "ProZipSetup*.exe", "WinClean_*.dll", "WinBoostSetup*.dll",
    "SuperClipSetup.dll", "load_pkg_res.dll", "ludashi_lite_jifeng_sem.exe"
)
foreach ($td in @("C:\.temp", $env:TEMP) | Where-Object { Test-Path $_ }) {
    foreach ($pat in $tempDropperPatterns) {
        Get-ChildItem -Path $td -Filter $pat -File -ErrorAction SilentlyContinue | ForEach-Object {
            if ($DryRun) {
                Write-Host "  [DryRun 将删除临时释放文件] $($_.FullName)" -ForegroundColor Magenta
            } else {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
                Write-Host "  [已删除临时文件] $($_.FullName)" -ForegroundColor Green
            }
        }
    }
}

# Remove shortcuts (.lnk) pointing to NearGaleStore / junkware
$lnkDirs = @(
    (Join-Path $env:USERPROFILE "Desktop"),
    (Join-Path $env:PUBLIC "Desktop"),
    (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"),
    (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs")
) | Where-Object { Test-Path $_ }

$wsh = New-Object -ComObject WScript.Shell
foreach ($ld in $lnkDirs) {
    Get-ChildItem -Path $ld -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $sc = $wsh.CreateShortcut($_.FullName)
            $tPath = "$($sc.TargetPath)"
            if (($_.Name -match "疾风应用市场|疾风软件市场|C盘瘦身大师|大师AI办公|小小书签|TabFlow|Pro解压缩|Windows清理优化|Win系统性能优化|超级剪切板|Deep Uninstaller") -or
                ($tPath -match $taskPattern)) {
                if ($DryRun) {
                    Write-Host "  [DryRun 将删除快捷方式] $($_.FullName) -> $tPath" -ForegroundColor Magenta
                } else {
                    Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
                    Write-Host "  [已删除快捷方式] $($_.FullName)" -ForegroundColor Green
                }
            }
        } catch {}
    }
}

# --- 9. Delete residual registry keys ---
Write-Step "[6/7] 清理残留注册表项"
foreach ($name in $regTargetNames) {
    $keys = @(
        "HKLM:\SOFTWARE\$name",
        "HKLM:\SOFTWARE\WOW6432Node\$name",
        "HKCU:\SOFTWARE\$name",
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\$name",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$name",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\$name"
    )
    foreach ($k in $keys) {
        if (Test-Path $k) {
            if ($DryRun) {
                Write-Host "  [DryRun 将删除注册表键] $k" -ForegroundColor Magenta
            } else {
                Remove-Item -Path $k -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "  [已删除注册表键] $k" -ForegroundColor Green
            }
        }
    }
}

# Remove temp state file
if (-not $DryRun -and (Test-Path $stateFile)) {
    Remove-Item -Path $stateFile -Force -ErrorAction SilentlyContinue
}

# --- 10. Restore Normal Windows Boot ---
Write-Step "[7/7] 恢复 Windows 正常开机模式"
if (-not $DryRun) {
    bcdedit /deletevalue "{current}" safeboot 2>$null | Out-Null
    Write-Host "[OK] 已清除 safeboot 标记，下次重启将恢复正常 Windows 模式！" -ForegroundColor Green
    Write-Host "提示：回到正常模式后，请运行 03_Run_FixBrowser_Verify.bat 修复浏览器主页并做终检。" -ForegroundColor Cyan
    if (Ask-YesNo "`n是否立即重启电脑返回正常模式？" $true) {
        Stop-Transcript | Out-Null
        shutdown.exe /r /t 5 /c "清理完成，正在重启恢复正常 Windows 模式..."
        exit 0
    }
} else {
    Write-Host "[DryRun] 预览模式下未修改 bcdedit 启动配置。" -ForegroundColor Magenta
}

Stop-Transcript | Out-Null
Write-Host "`n第 2 步执行完毕！日志已保存至: $logFile" -ForegroundColor Green
