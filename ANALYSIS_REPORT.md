# 恶意伪装下载器 `抖音直播伴侣_bl402647370.exe` 沙盒深度分析与 Windows 处理指南

> [!CAUTION]
> **高危商业流氓软件（PUA/Adware/捆绑下载器）告警**：该下载链接并非抖音官方安装包，而是**成都奇鲁科技有限公司（鲁大师母公司）**签发的 VMProtect 3.x 加壳多阶段云控下载器。运行后不仅会请求管理员（UAC）权限并静默安装**疾风应用市场（NearGaleStore）全家桶**、**6 个内核级自保护驱动**与 **Svchost 后台复活服务**，还会**锁死 12 款主流浏览器主页**、**向 `explorer.exe` 注入 DLL 劫持其他软件安装器**，并在 5 秒后通过云端策略批量静默/诱骗安装 **10 余款垃圾捆绑软件**（部分软件甚至特意带 `--nounist` / `/de_deskshort` 参数隐藏卸载入口和图标）。

---

## 1. 分析结论摘要

| 项目 | 实测分析结果 |
| :--- | :--- |
| **目标链接** | `https://cdn-file-ssl.ludashi.com/downloader/temp_package/2026-12/%E6%8A%96%E9%9F%B3%E7%9B%B4%E6%92%AD%E4%BC%B4%E4%BE%A3_bl402647370.exe` |
| **伪装文件名** | `抖音直播伴侣_bl402647370.exe`（通用壳程序，同一二进制在野也被重命名为 `单词风暴_b015226917.exe`、`腾讯会.议_bl373837800.exe` 等用于搜索引擎 SEM 仿冒下载站） |
| **实际身份** | 鲁大师/奇鲁系云控高速下载器（版本 `6.1025.1275.411`，文件大小 `5,336,536` 字节） |
| **数字签名** | DigiCert 签发的有效 EV 代码签名，主体：**成都奇鲁科技有限公司**（统一社会信用代码 `91510100394487762T`，时间戳 `2025-05-06 11:09:41 UTC`） |
| **保护与对抗** | VMProtect 3.x 加壳（`.inx0`/`.inx1` 节）、UAC `requireAdministrator` 强制提权、探测本机 **11 款主流杀毒/管家软件**并上报云端、内置反调试（`IsDebuggerPresent` 干扰密钥派生） |
| **实际危害等级** | **高危（流氓捆绑 + 内核自保护 + 浏览器劫持 + 资源管理器注入 + 后台驻留复活）** |
| **沙盒分析方式** | 全程在 macOS 隔离环境中以静态逆向 + 纯 CPU 模拟（Unicorn x86 脱壳）+ 协议还原与加密报文解密完成，**未执行任何 Windows 可执行文件** |

---

## 2. 完整多阶段下载与攻击链路

该样本采用**四阶段云控动态分发架构**，并混用 `Blowfish-ECB`、`XOR` 自定义 7z 封装与 `HKDF-SHA256 + AES-256-GCM` 等多种加密算法规避静态查杀与流量审计：

```mermaid
flowchart TD
    S1["Stage 1: 抖音直播伴侣_bl402647370.exe<br/>VMProtect 3.x 加壳 · UAC 提权 · 探测 11 款杀软"]
    API1["云控配置接口<br/>softmgr-cfg.ludashi.com/inst/get3<br/>Blowfish-ECB 加密通信 · 参数 c=402647370"]
    S2A["Stage 2a: LogicBase.dll<br/>主加载器 BasicEntry"]
    S2B["Stage 2b: PCStoreSetup_officialwebsite.dll<br/>依赖安装模块 1.2925.1135.1217"]
    S3["Stage 3: PCStoreSetup_officialwebsite.exe<br/>疾风应用市场 NearGaleStore 全家桶 20.14 MB · 51 个文件"]

    M1["底层驻留与对抗<br/>6个内核自保护驱动 GHallProtect*.sys<br/>Svchost复活服务 NStoreSvc.dll<br/>计划任务 Gt.exe /autorun"]
    M2["劫持与监控模块<br/>guardhp.exe 锁死12款浏览器主页 hao.360.cn<br/>Basic.tpi 窃取历史/篡改书签<br/>store_dist_x64.dll 注入 explorer.exe"]
    M3["内置组件与依赖<br/>360安全卫士/软件管家 OEM SDK<br/>鲁大师硬件组件 ComputerZ12<br/>GameTray 页游托盘 · Edge WebView2"]

    API2["Stage 4a: api.ludashi.com/pc/cnf/installupV2<br/>Blowfish-ECB 解密实测 · 延迟 5 秒触发"]
    API3["Stage 4b: api.ludashi.com/pc/Cnf/AiAppPromotionConfig<br/>Blowfish-ECB 解密实测"]
    API4["Stage 4c: intf-pc.ludashi.com/common/StoreDist<br/>AES-256-GCM + HKDF 解密实测"]

    P1["10 款捆绑垃圾软件<br/>鲁大师 / Deep Uninstaller / TabFlow / 小小书签 / Pro解压缩<br/>Windows清理优化 / 大师AI办公 / C盘瘦身大师 / Win系统性能优化 / 超级剪切板"]
    P2["4 款推广软件 6 个 CPA 渠道<br/>千问 /VERYSILENT · 豆包 · 优酷客户端 · 醒图专业版"]
    P3["竞品安装器拦截抢量<br/>监控并拦截他渠道 Doubao Installer.exe<br/>劫持切换为鲁大师自有渠道"]

    S1 -->|"解析文件名 c=402647370 + 本机杀软位图"| API1
    API1 --> S2A
    API1 --> S2B
    S2A --> S3
    S2B --> S3
    S3 --> M1
    S3 --> M2
    S3 --> M3
    S3 -->|"Plugin/inst_pop.tpi"| API2
    S3 -->|"Plugin/inst_pop.tpi"| API3
    S3 -->|"Plugin/store_dist.tpi"| API4
    API2 --> P1
    API3 --> P2
    API4 --> P3
```

### Stage 1 杀软指纹探测行为

在调用云控接口前，脱壳后的 Stage 1 内存镜像会使用 Blowfish 解密内置列表，检测系统中是否安装了以下 **11 款安全/管家软件**，编码为位掩码 `av` 上报给服务器以动态调整对抗策略（且在 Stage 3 服务安装器 `NStoreSvc.dll` 中明确存在针对火绒的规避日志 `CInstallSvc hr give up`）：

- 360 安全卫士 (`360Safe.exe`)、360 杀毒 (`360sd.exe`)
- 火绒安全 (`HipsMain.exe`)
- 腾讯电脑管家 (`QQPCTray.exe`)
- 微软电脑管家 (`msac.ico`)
- 金山毒霸 (`kismain.exe`)
- 2345 安全卫士 (`2345MPCSafe.exe`)
- 联想电脑管家 (`LenovoPcManager.exe`)
- 卡巴斯基 (`avp.exe`)
- 百度卫士 (`bdicon.ico`)、以及安全模块 `ecmds.exe`

---

## 3. 会下载/安装的垃圾软件与流氓模块完整清单

通过在沙盒中直接解密并提取 Stage 2/3 离线安装包（51 个文件）以及实时模拟客户端参数请求并解密 Stage 4 云控接口，已确认该链接会导致以下**四大类**垃圾软件与流氓模块落地：

### 3.1 第一类：强制静默安装的底层“全家桶”与流氓功能模块（必然安装）

无论用户是否只需要“抖音直播伴侣”，运行该 exe 后都会**先行静默安装**整套 **20.14 MB 的疾风应用市场（NearGaleStore）**，并在其中夹带以下高侵入性模块：

| 模块/软件名 | 关键文件 | 实际流氓行为与技术细节 |
| :--- | :--- | :--- |
| **疾风应用市场 / 疾风软件市场** (`NearGaleStore`) | `Ghall.exe`、`Gt.exe`、`uninst.exe`、`update.exe`、`Safelive.dll` | 假借提供“抖音直播伴侣”（`softid=26082702`）名义强制落地的第三方下载器/广告平台；带 `--show=3 --exg=1` 参数运行，具备后台静默自动升级能力（`update.ludashisafe.com`）。 |
| **6 个内核级自保护驱动** | `GHallProtectWin10_x64.sys`、`GHallProtectWin10.sys`、`GHallProtectSlim_x64.sys`、`GHallProtectSlim.sys`、`GhallProtectEx_x64.sys`、`GhallProtectEx.sys` | 注册驱动服务 `GHallProtect` / `GHallProtectWin7` 与内核设备 `\\.\hardwareprotect`（签名描述 `鲁大师硬件防护`），在 Ring 0 内核层阻止普通用户直接结束进程或删除其文件与注册表。 |
| **后台守护与复活服务** | `lpi\NStoreSvc.dll` | 以系统服务方式挂载到 `svchost.exe -k netsvcs`（服务名 `SpSvc` / `StoreSvc` 等，描述伪装为 `general protect service` 或带拼写错误的 `genral protect service`）。监听系统休眠唤醒事件（`PBT_APMRESUMESUSPEND`），被手动结束进程后会**自动复活**托盘程序（`RescueLudashiTray`），并内置 `ProductInfo.dat` 对奇鲁系 **21 款全家桶软件互保复活**。 |
| **12 款浏览器主页劫持与锁定模块** | `Utils\guardhp.exe`、`Utils\hp_edge_assist.exe` | 强制篡改并锁定浏览器主页为带推广渠道号的 **`hao.360.cn`**。覆盖 Chrome（含绕过 v10/v20 `encrypted_hash` 完整性校验）、Microsoft Edge（含绕过 `edge_enclave` 校验）、360安全/极速/AI浏览器、2345浏览器（含 EncodeV3 编码）、QQ浏览器、搜狗、猎豹、联想、夸克、IE 共 12 款浏览器。 |
| **浏览器历史窥探与书签篡改模块** | `Plugin\Basic.tpi` | 读取用户 Chrome 浏览历史（`CBrowserChrome::GetHistoryInfo`），并可向 Chrome、Edge、Firefox、360、2345、QQ、联想等浏览器注入或篡改加密书签。 |
| **资源管理器 DLL 注入与安装器劫持** | `Plugin\store_dist.tpi`、`store_dist_helper_x64.exe`、`store_dist_x64.dll` | 通过 `SetWindowsHookEx` 钩挂 `Shell_TrayWnd` 将 `store_dist_x64.dll` 注入 `explorer.exe`。监控用户后续运行的其他软件安装程序，命中云端规则后**可强行终止原安装进程（`action=terminate`）**并弹出疾风应用市场自有渠道截流。 |
| **360 软件管家 OEM SDK** | `360Base.dll`、`360NetBase.dll`、`360OemSdk.dll` | 深度集成 360 开放软件库分发引擎（`https://cdn-api.opensoft.360.cn/main/sdk/v1/soft/get_download`），用于在后台拉取和静默下发第三方及 360 系软件。 |
| **鲁大师核心硬件监控组件** | `Utils\ComputerZ12.dll`、`ComputerZ12_x64.dll`、`ComputerZ12_helper_x64.exe` | 植入鲁大师底层硬件信息采集与指纹识别模块，同时在 Stage 1 参数中已预置面向鲁大师托盘的隐藏参数（`/NoFloat /disable_panel /disable_temp_alarm /HideBand`）。 |
| **页游推广与游戏模式监控** | `game\GameTray.dll`、`game\ModeIdentify.dll` | 常驻监控 8 款浏览器进程（Chrome/Edge/360/2345/QQ/搜狗/UC/Firefox），用于触发网页游戏弹窗与托盘推广。 |
| **Microsoft Edge WebView2 运行时** | `Utils\EdgeInst.dll`、`Utils\EdgeWeb.exe` | 静默检测并从 `cdn-file-ssl-pc.ludashisafe.com` 补装 WebView2，专门用于渲染云端 HTML 弹窗捆绑界面（如 `sem_third_bing.html`、`lds-quark-popup.html`）。 |

---

### 3.2 第二类：云端实时推送的 10 款捆绑垃圾软件（`installupV2` 实测解密）

在疾风应用市场安装完成 **5 秒后**（`delay_time: 5`），`Plugin\inst_pop.tpi` 会向 `http://api.ludashi.com/pc/cnf/installupV2` 请求加密配置（密钥 `66BA3C6C-4891-458F-9B66-405F351004B8`），拉取广告弹窗页面 `https://www1.ludashi.com/cms/pcweb/sem_third_bing.html` 并按 CPA 分成价格（`price` 字段）批量静默/诱骗安装以下 **10 款垃圾捆绑软件**（全部标注 `really_install: true`）：

> [!WARNING]
> **高度隐蔽的恶意静默参数**：观察下列云控下发的安装命令可见，多款捆绑软件使用 `/s /nostart`、`--nounist`（**不创建卸载项**）、`/de_deskshort /de_startmenu`（**不创建桌面图标和开始菜单项**）、`--desktop_shortcut_delay=2`（**延迟创建桌面快捷方式以迷惑用户溯源**）等流氓参数，普通用户极难察觉电脑何时被偷偷装上了这些软件。

| 序号 | 垃圾软件名称 | 标识 (`soft_id`) | CPA 标价 | 实际下载源与文件（DLL/EXE） | 静默安装命令与流氓特征 | 注册表落地位置 / 主程序 |
| :---: | :--- | :--- | :---: | :--- | :--- | :--- |
| 1 | **鲁大师**（极速/疾风渠道版） | `ludashi` | `0.200` | `cdn-file-ssl-pc.ludashi.com/.../load_pkg_res.dll` → `ludashi_lite_jifeng_sem.exe` | `/S /NOSTART --desktop_shortcut_delay=2 --pid={pid}`（**延迟释放桌面图标**） | `HKLM\SOFTWARE\Ludashi` (`ComputerZ_CN.exe`) |
| 2 | **TabFlow 多标签文件管理器** | `tflow` | `0.174` | `cdn-ali-file.fishwantg.com/.../TabFlowSetup_Full_bmp_officialwebsite.dll` | `--pid={pid} /a /sem`（静默自动安装） | `HKLM\SOFTWARE\TabFlow` (`TabFlow.exe`) |
| 3 | **Deep Uninstaller**（深度卸载器） | `deepunst` | `0.173` | `cdn-file-ssl-monidashi.ludashi.com/.../DeepUninstallerSetup_officialwebsite.dll` | `--pid={pid} /s`（完全静默安装） | `HKLM\SOFTWARE\Deep Uninstaller` (`DeepUninstaller.exe`) |
| 4 | **小小书签** | `lmark` | `0.172` | `cdn-ali-file.fishwantg.com/.../littlemark_Full_officialwebsite.dll` | `--pid={pid} /S`（静默安装并常驻托盘） | `HKLM\SOFTWARE\littlemark` (`littlemarkTray.exe`) |
| 5 | **Pro 解压缩** | `ProZip` | `0.167` | `cdn-file-ssl-pc.ludashi.com/.../prozippaire_0907.dll` → `cdn-file.szyrtech.com/.../ProZipSetup_1.0.0.1075.exe` | `/S --nostart --optimize --nounist --nostartmenu /with_sem`（**故意隐藏卸载项与开始菜单**；若已装芒果压缩 `MangoZip` 则避让） | `HKLM\SOFTWARE\ProZip` (`ProZip.exe`) |
| 6 | **Windows 清理优化** | `WinClean` | `0.154` | `cdn-txy-file.chixiatech.com/pc/winclean/WinClean_1.9326.1210.1117.dll` | `/S --pid={pid}`（完全静默安装） | `HKLM\Software\WinClean` (`WinClean.exe`) |
| 7 | **大师 AI 办公** | `aioffice` | `0.151` | `cdn-file-ssl-monidashi.ludashi.com/.../AIOfficeSetup_officialwebsite.dll` | `--pid={pid} /s /nostart`（静默后台安装） | `HKLM\SOFTWARE\AIOffice` (`AIOffice.exe`) |
| 8 | **C 盘瘦身大师** | `creduce` | `0.136` | `cdn-ali-file.cdjbzn.top/.../CReduceSetup.dll` | `--pid={pid} /s /nostart /de_deskshort /de_startmenu`（**静默且隐藏桌面与开始菜单图标**） | `HKLM\SOFTWARE\CReduce` (`CReduce.exe`) |
| 9 | **Win 系统性能优化** | `winboost` | `0.118` | `cdn-file-ssl-monidashi.ludashi.com/.../WinBoostSetup_officialwebsite.dll` | `--pid={pid} /s`（完全静默安装） | `HKLM\SOFTWARE\WinBoost` (`WinBoost.exe`) |
| 10 | **超级剪切板** | `mlclip` | `0.094` | `cdn-ali-file.xhyktech.com/.../SuperClipSetup.dll` | `--pid={pid} /s`（完全静默安装） | `HKLM\SOFTWARE\SuperClip` (`SuperClip.exe`) |

此外，该接口还同步下发了 `traffic_softs` 每日轮询弹窗分组（`pop_interval_sec: 86400`，每 24 小时可触发一次），涵盖 **`360_group`（360 系产品组）**、**`filepreview_group`（文件预览工具组）**、**`app_lock_group`（应用锁工具组）** 与 **`system_setting_group`（系统设置工具组）**，后续会随云端策略持续动态新增推送软件。

---

### 3.3 第三类：云端推送的 4 款商业推广软件与竞品劫持目标（实测解密）

1. **AI/桌面应用弹窗推广接口**（`http://api.ludashi.com/pc/Cnf/AiAppPromotionConfig`，密钥 `5A9C2F7D-3B81-42E6-8F1D-7C4B902A5E8F`，渲染页面 `lds-quark-popup.html` / `lds-quark-popup-v2.html`）实测下发以下 **4 款第三方客户端（共 6 个 CPA 推广包）**：
   - **千问电脑版** (`qianwen`)：下载自 `download.qianwen.com/...&ch=pcqwen@cpa_ludashipcqw_ludashi`，配置了强静默自启参数 **`/VERYSILENT /SUPPRESSMSGBOXES --force-run /CURRENTUSER`**。
   - **豆包电脑版** (`doubao` / `doubao_bhb` / `doubao_aga`)：共 3 个不同 CPA 渠道包（分别托管于 `cdn-file-ssl-pc.ludashi.com` 与 `lf9-apk.ugapk.cn`）。
   - **优酷客户端** (`youku_djd`)：`youkuclient_setup_9.5.3.1001_masterlu1.exe`（鲁大师专属推广包）。
   - **醒图专业版** (`xingtu`)：`retouchpro-v1.9.1-win32-x64-retouch_pc_hw_xt_qxaidh.exe`。

2. **资源管理器安装器劫持规则接口**（`http://intf-pc.ludashi.com/common/StoreDist`，AES-256-GCM + HKDF 解密，密钥 `8C1CC134-4112-47EB-9988-A7EFDD48FB09`）实测下发规则：
   - 目标匹配：`OriginalFilename = Doubao Installer.exe`、`ProductName/FileDescription = Doubao Installer`、签名 `北京春田知韵科技有限公司`。
   - 劫持动作：当用户自行下载并运行其他来源的豆包安装包时，注入到 `explorer.exe` 中的 `store_dist_x64.dll` 会将其拦截并弹出 `https://www.ludashi.com/cms/page/install_remind.html`，强行诱导/替换为疾风应用市场渠道（`soft_id=34199`）以窃取推广分成。

---

### 3.4 第四类：内置 21 款“奇鲁/鲁大师全家桶”互保监控列表

解密本地加密文件 `Utils\ProductInfo.dat`（Blowfish 密钥 `0B366EA2-A363-4D44-965A-A63918D5B6A9`）发现，疾风应用市场内置了成都奇鲁系全部 **21 款产品**的注册表与进程清单，供 `NStoreSvc.dll` 等模块协同检测与互保拉起：
- 鲁大师 (`ludashi`)、鲁大师精简版 (`ldslite`)、鲁大师企业版 (`entludashi`)、鲁大师组件 (`ludashicata`)
- 360 壁纸 (`bizhi` / `360wpapp.exe`)、光环桌面 (`halo` / `HaloDesktop.exe`)、简桌面 (`jiandesk` / `JianDesk.exe`)
- 鲁大师游戏库 (`gamemaster`)、游戏盒 (`yxhbox`)、乐游游戏盒 (`lybox`)、奇遇游戏盒 (`qybox`)
- 快看图 (`kantu` / `QuickSeeImg.exe`)、火凤浏览器 (`browser` / `FirePhoenix.exe`)、百知搜 (`bzysearch` / `BzySearch.exe`)、多标签资源管理器 (`tabxexplorer` / `TabXExplorer.exe`)、小说阅读器 (`mynovel` / `NovelReader.exe`)
- 软件商店马甲族：`PCStoreX` (`pcstore`)、`winappstore`、`jianstore`、**`NearGaleStore`（疾风应用市场）**、`Ultra Uninstaller` (`ultrauninstaller`)

---

## 4. 威胁指标（IOCs）汇总

### 4.1 核心文件哈希

| 阶段 / 模块 | 文件名 | 大小 (Bytes) | MD5 | SHA-256 |
| :--- | :--- | ---: | :--- | :--- |
| Stage 1 伪装壳 | `抖音直播伴侣_bl402647370.exe` | 5,336,536 | `39EF6D1077112557F27EA07AFA407626` | `a216debace43f80a4d28d73c4e1c8b492669f2107c6ebb2eebcfb1ab2b3ec16d` |
| Stage 2 加载器 | `LogicBase.dll` | 1,319,960 | `5CCADC2F68F8553DBD95ED89CCC21F5C` | `223fe18a262af74ef139b9777ac48969f25ad5e15a0c39bc715983ef18b3997e` |
| Stage 2 依赖模块 | `PCStoreSetup_officialwebsite_1.2925.1135.1217.dll` | 8,972,096 | `ED45C0297121743E2091DF9450A05DD3` | `3728db77f59d65f52fb703f8f006131debf7b16a961cd41fc3299f1055663d03` |
| Stage 3 安装包 | `PCStoreSetup_officialwebsite.exe` | 20,141,208 | `262B11ED9BEFECC2229BF04CFF057AB8` | `fd037f23e6bf88ba88925b22eaac0eecd960de342b4b0e33a6e73af3677ba443` |
| 主程序 | `Ghall.exe` | 2,393,112 | `89E2AA26F5693A54A3FB8467B26492FA` | `e6d4608d81031d2b21d82dfc8f6a65e9a12f5b95a89d20b129182d632070fc15` |
| 托盘驻留 | `Gt.exe` | 2,090,520 | `DAAA6C4E420C49988E434AAF20C998F6` | `63449126d0174f8934d5b08e9af2fca85a5e2d4966d50f702d681c66599a7a33` |
| 复活守护服务 | `lpi\NStoreSvc.dll` | 717,784 | `4FCAB92741C716A2743676CA18900B88` | `f6df506a259b9efaa5a1f958c1fb0c8a698cb0208ad147e4d297446f972b7b72` |
| 浏览器主页锁 | `Utils\guardhp.exe` | 4,580,376 | `FEDCB6A3C9986DA2DDD82EB6D2417083` | `976c92abfe2c894b1b3664e00f21e50981d25ba68f3dcf7f282fa7fd85504280` |
| Edge 辅助篡改 | `Utils\hp_edge_assist.exe` | 1,119,192 | `CF0FD10C2AF2A4AF19DCFB82089140C9` | `714ebe2972fb2612183bf2e2044e89ba231395307939ba2695708ebb91a77ccc` |
| 竞品劫持插件 | `Plugin\store_dist.tpi` | 891,416 | `660FE0097CC293622143B28B5682EE7A` | `9eb6849f1c65319c62f278d70ed62aa6dba8bac0b3122416b3efa608f156c15ea` |
| 注入 DLL | `Plugin\store_dist_x64.dll` | 764,440 | `B60C1931008480DBAE017BB898674ECB` | `4b99069e4ec71f04dbcf7acb361abb2327f93507cd85d0ca7bc097f8195518e8` |
| 捆绑推送插件 | `Plugin\inst_pop.tpi` | 1,467,416 | `1A7622FF8D7AEAC09A68035D210B8318` | `7b2af2727852f2ddd7df6fbe39fa42b52fb7d231f7aac82a06b476e4dcda5fea` |
| 内核保护驱动 | `GHallProtectWin10_x64.sys` | 134,880 | `001D01F0BA10C31E22781D128A81793A` | `5fb6efbabcd9ad64c21baf0119b89d20f7d342c15d6339939d2c69a65ebb298b` |

### 4.2 关键网络 IOC（域名与云控接口）

- **Stage 1/2/3 分发与配置**：`cdn-file-ssl.ludashi.com`、`softmgr-cfg.ludashi.com/inst/get3`、`down-package.ludashicdn.com`、`cdn-file-ssl-pc.ludashi.com`、`cdn-hsy-titan-test.ludashi.com`、`cdn-file-ssl-pc.ludashisafe.com`、`update.ludashisafe.com`
- **PCDN 节点**：`meta.titannetwork.cn`、`gw.titannetwork.cn`
- **Stage 4 捆绑与劫持接口**：`api.ludashi.com/pc/cnf/installupV2`、`api.ludashi.com/pc/Cnf/AiAppPromotionConfig`、`api.ludashi.com/pc/Cnf/ProcessProductInsPkgConfig`、`intf-pc.ludashi.com/common/StoreDist`、`cdn-api.opensoft.360.cn`
- **第三方马甲软件分发域名**：`cdn-file-ssl-monidashi.ludashi.com`、`cdn-ali-file.fishwantg.com`、`cdn-ali-file.cdjbzn.top`、`cdn-file.szyrtech.com`、`cdn-txy-file.chixiatech.com`、`cdn-ali-file.xhyktech.com`

### 4.3 关键主机持久痕迹

- **核心注册表**：`HKLM\SOFTWARE\NearGaleStore`、`HKLM\SOFTWARE\ComMaster`、`HKLM\SOFTWARE\CommonDown`、`HKLM\SOFTWARE\Ludashi`（及 32 位视图 `WOW6432Node` 下同名项）
- **内核驱动与设备**：驱动服务 `GHallProtect` / `GHallProtectWin7`，设备名 `\\.\hardwareprotect`
- **守护服务**：`HKLM\SYSTEM\CurrentControlSet\Services\<动态名>`（常见 `SpSvc` / `StoreSvc` / `HpSvc`，`Parameters\ServiceDll` 指向 `NStoreSvc.dll`，描述含 `general protect service` 或 `genral protect service`）
- **命名管道与互斥体**：`Global\{53AE683E-2DAE-4928-A9D0-7A34AD5D548}_NStore`、`\\.\PIPE\4C44A0A6-9C0C-4C81-8E0D-53110E540D90_NStore`、`\\.\PIPE\86516317-3B4A-4EDA-87C2-CBE364AB4ABC_NStore`

---

## 5. Windows 系统处理与彻底清除指南

### 场景 A：仅下载了文件，但**尚未双击运行**

1. **直接彻底删除文件**：选中 `抖音直播伴侣_bl402647370.exe`，按 `Shift + Delete` 永久删除（无需担心残留，静态文件未执行不会感染系统）。
2. **清理浏览器下载来源记录**：关闭刚才打开的仿冒下载网页（常见于搜索引擎前排标注“广告/推广”的假官网，如 `*.wlygrowth.com` 等第三方引流页）。
3. **从唯一官方渠道获取正版**：
   - 抖音直播伴侣官方网站：`https://streamingtool.douyin.com` 或通过抖音官网 `https://www.douyin.com` 导航进入。
   - 运行前右键点击安装包 → **属性** → **数字签名**，确认签名方为字节跳动关联主体（如“北京抖音科技有限公司”等），切勿运行签名为“成都奇鲁科技有限公司”的安装包。

---

### 场景 B：**已经双击运行**（高风险）—— 8 步彻底清除方案

> [!IMPORTANT]
> **为什么不能直接手动删除文件夹？**
> 因为该软件加载了内核驱动 `GHallProtect*.sys` 和 Svchost 复活服务 `NStoreSvc.dll`：直接强删会被内核拒绝访问，直接杀进程会被服务拉起复活；此外如果直接删掉 `guardhp.exe` 而不解锁，Edge/Chrome 的加密主页策略仍可能保持被篡改状态。**请务必严格按以下顺序操作。**

#### 第 1 步：立即断网，先利用内置卸载与解锁命令（正常模式下）

先**断开网络连接**（拔网线或关闭 Wi-Fi），防止 `inst_pop.tpi` 和 `Safelive.dll` 继续从云端拉取新一批垃圾软件。

1. 打开 **设置 → 应用 → 已安装的应用**（或 `Win + R` 输入 `appwiz.cpl`），按**安装日期降序**排列，依次卸载以下可能已被静默装入的软件：
   - **疾风应用市场** / **疾风软件市场**（`NearGaleStore`）
   - **鲁大师**（如非你自己主动安装）
   - **Deep Uninstaller**、**C盘瘦身大师**（`CReduce`）、**大师AI办公**（`AIOffice`）、**小小书签**（`littlemark`）、**TabFlow多标签文件管理器**（`TabFlow`）、**Pro解压缩**（`ProZip`）、**Windows清理优化**（`WinClean`）、**Win系统性能优化**（`WinBoost`）、**超级剪切板**（`SuperClip`）
   - **千问**、**豆包**、**优酷客户端**、**醒图**（如非你主动安装）
2. **特别注意（解锁浏览器主页）**：如果疾风应用市场目录仍存在（可通过注册表 `HKLM\SOFTWARE\WOW6432Node\NearGaleStore` 的 `Setup Path` 查到），在删除其目录**之前**，以**管理员身份打开 PowerShell** 运行一次其自带主页解锁参数（从 `uninst.dll` 逆向确认）：
   ```powershell
   $dir = (Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\NearGaleStore","HKLM:\SOFTWARE\NearGaleStore" -ErrorAction SilentlyContinue)."Setup Path" | Select-Object -First 1
   if ($dir -and (Test-Path "$dir\Utils\guardhp.exe")) {
       Start-Process "$dir\Utils\guardhp.exe" -ArgumentList "/UnInstallDesk /LockHomePagePath=`"$dir`"" -Wait
   }
   ```

#### 第 2 步：进入 Windows 安全模式（关键：绕过内核自保护与服务复活）

`Pro解压缩`、`C盘瘦身大师` 等软件带有 `--nounist` 隐藏卸载入口，且 `NStoreSvc.dll` 与 `GHallProtect*.sys` 常在卸载后残留。请进入**安全模式**进行无阻断清扫：

- 按住键盘 `Shift` 键不放 → 点击 **开始菜单 → 电源 → 重启**
- 依次选择：**疑难解答 → 高级选项 → 启动设置 → 重启**
- 重启后按数字键 **`4`**（启用安全模式，保持断网）

#### 第 3 步：在安全模式下，管理员 PowerShell 一键排查并终止残留进程

右键“开始”图标 → 选择 **终端（管理员）** 或 **Windows PowerShell（管理员）**，运行：

```powershell
# 1. 终止疾风应用市场及所有已知捆绑垃圾软件进程
$procs = @(
    "Ghall", "Gt", "guardhp", "hp_edge_assist", "EdgeWeb", "DumpUper", "update",
    "store_dist_helper_x64", "ComputerZ12_helper_x64", "dll_loader",
    "ComputerZ_CN", "ComputerZTray",
    "DeepUninstaller", "CReduce", "AIOffice", "littlemarkTray",
    "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip"
)
foreach ($p in $procs) {
    Stop-Process -Name $p -Force -ErrorAction SilentlyContinue
}

# 2. 重启 explorer.exe 以卸载被注入的 store_dist_x64.dll
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Process explorer.exe
```

#### 第 4 步：彻底停用并删除内核驱动与 Svchost 隐藏复活服务

因为 `NStoreSvc.dll` 可能动态创建服务名，请同时按**固定名称**与**特征扫描（路径/描述）**清理：

```powershell
# 1. 查找所有指向 NearGaleStore / NStoreSvc.dll / GHallProtect 或描述为 general/genral protect service 的服务
$badSvcs = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\*" -ErrorAction SilentlyContinue | Where-Object {
    $img = "$($_.ImagePath)"
    $desc = "$($_.Description) $($_.DisplayName)"
    $svcDll = (Get-ItemProperty "$($_.PSPath)\Parameters" -ErrorAction SilentlyContinue).ServiceDll
    ($img -match "GHallProtect|NearGale|NStore") -or
    ($svcDll -match "NStoreSvc|NearGale") -or
    ($desc -match "general protect service|genral protect service|硬件防护") -or
    ($_.PSChildName -in @("GHallProtect", "GHallProtectWin7", "SpSvc", "StoreSvc"))
}

# 先打印确认命中的服务列表
$badSvcs | Select-Object PSChildName, DisplayName, ImagePath | Format-Table -AutoSize

# 停止并删除这些服务
foreach ($s in $badSvcs) {
    $name = $s.PSChildName
    sc.exe stop $name | Out-Null
    sc.exe delete $name | Out-Null
    Write-Host "Deleted service: $name" -ForegroundColor Yellow
}
```

> [!TIP]
> 同时请运行 `regedit` 检查 `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SvcHost` 下的 `netsvcs` 多字符串值，若末尾被添加了上面删除的恶意服务名（如 `SpSvc` / `StoreSvc`），请将其对应行删除（切勿删除系统原有服务名）。

#### 第 5 步：删除计划任务与注册表开机启动项

```powershell
# 1. 查找并删除指向 NearGaleStore / Gt.exe / /autorun --from=task / 上述捆绑软件的计划任务
$badTasks = Get-ScheduledTask | Where-Object {
    $act = ($_.Actions | Out-String)
    ($act -match "NearGale|Gt\.exe|Ghall\.exe|/autorun --from=task|CReduce|ProZip|TabFlow|WinClean|WinBoost|SuperClip|DeepUninstaller|AIOffice|littlemark") -or
    ($_.TaskName -match "NearGale|NStore|Ludashi|Jifeng")
}
$badTasks | Select-Object TaskName, TaskPath | Format-Table -AutoSize
$badTasks | Unregister-ScheduledTask -Confirm:$false -ErrorAction SilentlyContinue

# 2. 检查开机自启注册表项（先打印，确认后按需 Remove-ItemProperty）
$runKeys = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)
foreach ($rk in $runKeys) {
    if (Test-Path $rk) {
        Write-Host "`n--- $rk ---" -ForegroundColor Cyan
        Get-ItemProperty $rk | Format-List
    }
}
```

#### 第 6 步：清理隐藏安装目录与残留注册表项

许多带 `--nounist` / `/de_deskshort` 的捆绑软件不会出现在“控制面板”，需直接按注册表中的 `Setup Path` 定位其安装文件夹并清理：

```powershell
# 1. 读取所有关联注册表项记录的安装路径并列出
$regTargets = @(
    "NearGaleStore", "ComMaster", "CommonDown", "Ludashi",
    "Deep Uninstaller", "CReduce", "AIOffice", "littlemark",
    "TabFlow", "ProZip", "WinClean", "WinBoost", "SuperClip"
)
$installDirs = @()
foreach ($name in $regTargets) {
    foreach ($root in @("HKLM:\SOFTWARE", "HKLM:\SOFTWARE\WOW6432Node", "HKCU:\SOFTWARE")) {
        $p = "$root\$name"
        if (Test-Path $p) {
            $sp = (Get-ItemProperty $p -ErrorAction SilentlyContinue)."Setup Path"
            if ($sp) { $installDirs += $sp }
            Write-Host "Found Registry: $p (Setup Path: $sp)" -ForegroundColor Yellow
        }
    }
}

# 2. 核对输出目录无误后，再取消下行注释执行删除（切勿误删个人数据目录）
# $installDirs | Select-Object -Unique | ForEach-Object { Remove-Item $_ -Recurse -Force -ErrorAction SilentlyContinue }
# foreach ($name in $regTargets) {
#     Remove-Item "HKLM:\SOFTWARE\$name","HKLM:\SOFTWARE\WOW6432Node\$name","HKCU:\SOFTWARE\$name" -Recurse -Force -ErrorAction SilentlyContinue
#     Remove-Item "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\$name","HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$name" -Recurse -Force -ErrorAction SilentlyContinue
# }
```

同时手动检查并删除以下位置的 `NearGaleStore`、`Ludashi` 及上述捆绑软件残留文件夹：
- `C:\Program Files (x86)\` 与 `C:\Program Files\`
- `%AppData%`（`C:\Users\<用户名>\AppData\Roaming\`）
- `%LocalAppData%`（`C:\Users\<用户名>\AppData\Local\`）
- `%ProgramData%`（`C:\ProgramData\`）
- `C:\.temp\` 以及 `%TEMP%`（清空临时释放的 `.dll` / `.exe` 安装器）

#### 第 7 步：修复被劫持的浏览器主页、快捷方式与策略

重启回到正常模式后，针对你使用的浏览器逐一核查：

1. **检查桌面与任务栏快捷方式**：右键 Chrome / Edge 等浏览器图标 → **属性** → 查看 **目标（Target）** 末尾是否被追加了 `https://hao.360.cn?...` 参数，如有请删除网址部分，只保留 `"...\chrome.exe"` 或 `"...\msedge.exe"`。
2. **清理浏览器组策略强制项**：检查注册表以下路径是否被写入 `HomepageLocation` / `RestoreOnStartupURLs` 指向 `hao.360.cn`，如有请删除：
   - `HKLM\SOFTWARE\Policies\Google\Chrome` & `HKCU\SOFTWARE\Policies\Google\Chrome`
   - `HKLM\SOFTWARE\Policies\Microsoft\Edge` & `HKCU\SOFTWARE\Policies\Microsoft\Edge`
3. **重置浏览器主页与检查书签**：在 Chrome/Edge 设置中检查“启动时”和“外观 → 显示主页按钮”，将异常的 `hao.360.cn` 改回默认，并清理被 `Basic.tpi` 插入的陌生广告书签。

#### 第 8 步：终检与加固（验证彻底干净）

1. **全盘与脱机查杀**：开启 **Windows 安全中心 → 病毒和威胁防护 → 扫描选项 → Microsoft Defender 防病毒(脱机扫描)**，并在“应用和浏览器控制 → 基于声誉的保护”中开启 **可能不需要的应用阻止（PUA 拦截）**。
2. **使用专业工具复核自启与驱动**：
   - 下载微软官方 **Sysinternals Autoruns**，切换到 `Logon`、`Scheduled Tasks`、`Services`、`Drivers` 标签页，搜索 `Ludashi`、`NearGale`、`Qilu`（奇鲁）、`GHall`、`NStore`，确保无任何漏网项。
   - 若经常需要下载国产桌面软件，建议安装 **火绒安全**（本次逆向证实该家族驱动与服务代码存在针对火绒的退让机制，且火绒自带弹窗拦截与流氓捆绑拦截规则）。
