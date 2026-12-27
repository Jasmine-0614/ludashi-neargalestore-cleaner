# 鲁大师 / 疾风应用市场 (`NearGaleStore`) 分析报告与 Windows 清理脚本套件

本仓库包含针对伪装下载器 `抖音直播伴侣_bl402647370.exe` 的完整安全沙盒深度分析报告，以及对应的 **Windows 三步彻底清理脚本套件**，用于安全绕过其内核级自保护驱动（`GHallProtect*.sys`）与 Svchost 进程复活服务（`NStoreSvc.dll`）。

- 📄 **完整逆向分析报告、垃圾软件清单与 IOC 指标**：见 [`ANALYSIS_REPORT.md`](./ANALYSIS_REPORT.md)
- 🛠️ **Windows 一键清理脚本**：见下方使用说明（仅包含纯文本 `.ps1`/`.bat` 源码，不含任何二进制样本）

## 使用前须知

1. **请将整个 `ludashi-cleaner` 文件夹复制到 Windows 桌面**（保持 `.bat` 与 `.ps1` 在同一目录）。
2. **先断网**：拔掉网线或关闭 Wi-Fi，防止云控在清理中途继续拉取新垃圾软件。
3. **直接双击 `.bat` 即可**：每个 `.bat` 会自动请求 UAC 管理员权限，并自动绕过 PowerShell 执行策略限制，无需手动敲命令。
4. **全程自动留日志**：每一步都会在桌面生成 `LudashiCleaner_StepX_*.log` 日志，方便核对。
5. **支持只读预览（DryRun）**：如果你想先看会删什么而不做任何改动，可以在管理员 PowerShell 中加 `-DryRun` 参数运行任意 `.ps1`：
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\step2_safemode_deepclean.ps1 -DryRun
   ```

---

## 执行顺序（严格按 1 → 2 → 3）

| 阶段 | 双击运行的文件 | 运行环境 | 完成的核心任务 |
| :---: | :--- | :--- | :--- |
| **第 1 步** | `01_Run_PreClean_SafeMode.bat` | **正常模式（先断网）** | 删除原伪装 exe → 记录各隐藏安装路径 → 调用 `guardhp.exe /UnInstallDesk` 解锁 12 款浏览器主页 → 调用自带卸载程序（可选卸载鲁大师/千问/豆包/优酷/醒图）→ 配置重启进入安全模式（自动检测 BitLocker 提醒）。 |
| **第 2 步** | `02_Run_SafeMode_DeepClean.bat` | **安全模式** | 强杀残留进程并重启 `explorer.exe` 卸载注入 DLL → 停删内核保护驱动 `GHallProtect*` 与 Svchost 复活服务 `NStoreSvc.dll` → 清理计划任务与开机启动项 → 彻底删除 9 款隐藏捆绑软件与疾风目录/临时文件/注册表 → **自动恢复正常开机模式**。 |
| **第 3 步** | `03_Run_FixBrowser_Verify.bat` | **正常模式** | 修复被追加 `hao.360.cn` 的浏览器快捷方式 → 清除浏览器强制组策略与 IE 首页 → 审计 Chrome/Edge 配置与 `hosts` → 可选开启 Defender PUA 保护与脱机扫描 → 输出 5 项终检报告。 |

---

## 安全保护机制

- **严格路径白名单护栏（`Test-SafeDeletePath`）**：脚本绝不会删除磁盘根目录、`C:\Windows`、`Program Files`、用户目录、桌面或文档，仅允许删除匹配已知流氓软件目录名的子目录。
- **精细清理 `SvcHost\netsvcs`**：仅移除被确认删除的恶意服务名，完整保留所有 Windows 系统原有服务。
- **可选软件交互确认**：对鲁大师、豆包、千问、优酷、醒图等用户可能自行安装过的软件均会单独询问 `[y/N]`，避免误删。
