# 律笺 · iPad 原生版（SwiftUI）

「律笺」的 iPadOS 原生工程（iPadOS 17.0+，同时支持 iPhone / iPad）。
与安卓版 v1.2.0 同一套卡片内容库、配色色板、计分与 28 天自适应计划规则，并复用同一份百度网盘同步文件格式（`/apps/律笺/lvjian/sync.json`，同步协议 schema v2，含 28 天计划步骤进度），可与手机端互通进度。

> 说明：本工程是在 Windows 上按安卓版逐屏迁移写出的源码，**尚未在 Xcode / Swift Playgrounds 里实际编译运行过**（Windows 没有 iOS 工具链）。首次打开若有少量编译报错，把红色报错文字或截图发我即可修正。

---

## 一、目录结构

```
LvjianIOS/
├── Lvjian.swiftpm/                   ★ iPad 上「Swift Playgrounds」直接打开的 App 包（不需要 Mac）
│   ├── Package.swift                 Swift Playgrounds App 清单（显示名「律笺」、支持 iPad/iPhone、竖屏+横屏）
│   ├── AppModel.swift                全局状态：导航、计时、评分写回、签到/计划、百度网盘授权与同步
│   ├── Domain/                       纯业务规则（与安卓 domain/ 一一对应）
│   │   ├── Models.swift              Card / ReviewState / DailyLog / Checkin / PlanState / PlanStepRow
│   │   ├── PlanData.swift            28 天计划表（Plan.days）、抽卡池、原书排序
│   │   ├── AdaptivePlan.swift        自适应 28 天计划：步骤评估、自动滚步、近 7 天配速与 ETA（同安卓 AdaptivePlan.kt）
│   │   ├── Scoring.swift             DateUtil / 计分 / 跨 00:00 时长切分 / 文案格式化
│   │   ├── Calendar.swift            打卡连续天数、学习日历、色阶（≤60/85/105/>105 分）
│   │   ├── ReviewScheduler.swift     R/S/D 复习调度、MasteryScores
│   │   ├── Mastery.swift             掌握度聚合、错点本、抽卡 pickDeck
│   │   ├── SyncModels.swift          SyncSnapshot（字段与安卓完全一致）
│   │   ├── SyncMerge.swift           幂等/交换/结合的合并规则
│   │   └── SeedValidator.swift       内置内容库完整性校验（4217 卡 / 3 科 177 专题 514 考点）
│   ├── Data/
│   │   ├── Settings.swift            UserDefaults：主题模式、每组张数、减少动画、百度 token（键名同安卓）
│   │   ├── Persistence.swift         Application Support/Lvjian/state.json（原子写入，替代 Room）
│   │   ├── ContentLoader.swift       读取并校验内置 cards_v1.json / framework_v1.json
│   │   └── ResourceBundle.swift      兼容 Xcode 与 Swift Playgrounds 两种资源位置
│   ├── Sync/
│   │   └── BaiduNetdiskClient.swift  百度网盘开放平台最小客户端（设备码授权、拉取、分片上传）
│   ├── UI/
│   │   ├── Theme.swift               由安卓 LvjianColors.kt 自动生成的日夜双色板（LvColors.day / .night）
│   │   ├── Components.swift          通用卡片/按钮/进度条/圆环/关键词高亮
│   │   ├── RootView.swift            启动入口、加载/错误页、Toast、iPad 左侧边栏
│   │   ├── HomeView.swift            首页（宣纸/墨夜笔触背景、今日任务笺、签到印章、底部「诵/目/录」）
│   │   ├── TodayView.swift           今日计划（主任务卡、错点/打卡迷你卡、本周 7 天）
│   │   ├── StudyView.swift           背卡（正面提示词 → 看释义 → 关键词高亮释义 → ★/△/✓/◎ 四档自评 → 完成页）
│   │   ├── FrameworkView.swift       知识框架（科目分段、搜索、专题展开、考点掌握状态）
│   │   ├── MistakesView.swift        错点本（全部/★/△ 筛选、看答案、合书说对了移出）
│   │   ├── StatsView.swift           学习统计（全库掌握度、学习时长月历、等级分布、分科目进度）
│   │   ├── SettingsView.swift        设置（主题、每组张数、28 天计划、百度网盘同步入口、减少动画）
│   │   ├── SyncView.swift            百度网盘同步页（设备码授权、立即同步、解除绑定、说明）
│   │   └── MenuSheetView.swift       「更多功能」底部菜单
│   └── Resources/
│       ├── cards_v1.json             4217 张卡片（与安卓版同一份）
│       ├── framework_v1.json         3 科 177 专题 514 考点
│       ├── Secrets.plist             ★ 百度网盘凭证（自己填，见下）
│       └── Assets.xcassets/AppIcon   1024 宣纸底 + 朱红「律」印章图标（留给 Xcode 打包使用）
├── Lvjian.xcodeproj/                 有 Mac 或云端打包时用的 Xcode 工程（引用同一份源码）
├── .github/workflows/build-ipa.yml   GitHub Actions：免费云端 Mac 编译未签名 IPA
└── README.md                         本说明
```

iPad 版新增的布局：在 iPad 横屏 / 分屏（regular 宽度）下，左侧是 216pt 固定侧边栏（品牌、首页 / 今日计划 / 知识框架 / 错点本〔带待清数量角标〕/ 学习统计 / 设置 / 百度网盘同步、底部 28 天进度 + 连续打卡 + 日夜切换），右侧内容居中（最大 900pt），背诵页最大 680pt。iPhone 或 iPad 窄分屏时与安卓手机版一致。

---

## 二、安装到 iPad（不需要 Mac，只需 iPad + 这台 Windows 电脑）

iPad 装不了安卓 APK；没有 Mac 也签不了独立 App。**但 iPad 上的 Swift Playgrounds 可以直接运行这个 App 包（`Lvjian.swiftpm`），不需要 Mac、不需要 Apple ID、不过期。** 唯一区别是每次要从 Swift Playgrounds 里点 ▶ 打开（没有桌面独立图标）。

### 1. 在 Windows 上填凭证（只有百度网盘同步需要）

用记事本打开 `LvjianIOS/Lvjian.swiftpm/Resources/Secrets.plist`，把百度网盘开放平台应用「律笺」的三个值填进对应 `<string>`（就是安卓工程 `LvjianApp/local.properties` 里的 `BAIDU_APP_ID` / `BAIDU_APP_KEY` / `BAIDU_SECRET_KEY`）：

```xml
<key>BAIDU_APP_ID</key>    <string>（你的 AppID）</string>
<key>BAIDU_APP_KEY</key>   <string>（你的 AppKey）</string>
<key>BAIDU_SECRET_KEY</key><string>（你的 SecretKey）</string>
```

- **不要把密钥贴到聊天窗口、截图或公开仓库里**；只填在这份本机文件里。
- 不填也能用，全部背诵功能离线可用，只是「百度网盘同步」会提示缺少凭证。

### 2. 把 `Lvjian.swiftpm` 文件夹传到 iPad

任选一种（推荐第 1 种）：

1. **iCloud 云盘（最稳）**：在 Windows 安装「iCloud」（Microsoft Store 免费）并用你的 Apple ID 登录，打开「iCloud 云盘」；把整个 `LvjianIOS\Lvjian.swiftpm` 文件夹复制到 `iCloud 云盘` 里。iPad 上「文件」App → iCloud 云盘 就能看到。注意：iCloud for Windows 有时会把 `Lvjian.swiftpm` 当成一个文件而不是文件夹；如果显示成文件而 Swift Playgrounds 打不开，改用第 2 种。
2. **压缩包 + 网盘/微信**：在 Windows 里进入 `LvjianIOS` 文件夹，右键 `Lvjian.swiftpm` → 压缩为 ZIP（得到 `Lvjian.swiftpm.zip`，**不要改文件夹名**）→ 通过百度网盘 / 微信 / QQ 发到 iPad → 在 iPad「文件」App 里点这个 zip 解压，得到 `Lvjian.swiftpm` 文件夹，放在「我的 iPad」或 iCloud 云盘里。

> 检查：解压/复制后点进 `Lvjian.swiftpm`，第一层里应当直接看到 `Package.swift`、`AppModel.swift`、`Data`、`Domain` 等；如果多套了一层同名文件夹，把里面的内容拖出来一层。

### 3. 在 iPad 上用 Swift Playgrounds 打开并运行

1. App Store 搜索安装 **Swift Playgrounds**（免费，Apple 出品）。
2. 打开 Swift Playgrounds → 左上角返回「我的游乐场」。
3. 点左上角 **「位置」**（或「浏览」）→ 找到第 2 步放好的 `Lvjian.swiftpm` → 点开。
4. 第一次会编译几秒到十几秒，然后点右上角 **▶ 运行**，就进入「律笺」全屏界面了（iPad 横屏自动出现左侧边栏）。
5. 以后每次：Swift Playgrounds → 我的游乐场 → 律笺 → ▶。

如果打开后 Swift Playgrounds 顶部出现红色报错（说明有个别代码没编译过），把报错内容发我，我改完你重新复制覆盖 `Lvjian.swiftpm` 再打开即可（学习记录保存在 App 自己的 Application Support 里，不会丢）。

> 提示：在 Swift Playgrounds 里直接运行只适合自用；想要桌面独立图标，需要走下面第四、五节的 Xcode / 云端打包方式。

---

## 三、和安卓手机互通进度

两端用的是同一个百度网盘文件：`我的应用数据 / 律笺 / lvjian / sync.json`（`/apps/律笺/lvjian`）。

推荐顺序（**第一次务必先拉再背**）：

1. **手机**（已装安卓版、已有进度）：设置 → 百度网盘同步 → 若未连接先点「连接百度网盘」完成设备码授权 → 点「立即同步」。
2. **iPad**：左侧边栏「百度网盘同步」（或首页齿轮 → 百度网盘同步）→「连接百度网盘」→ 页面出现 8 位授权码 → 点「打开百度授权页」在 Safari 里登录同一百度账号并确认 → 回到律笺自动变为「已连接」→ 点「立即同步」把手机进度拉下来合并。
3. 之后任一台设备背完点一次「立即同步」；另一台开始前点一次「立即同步」即可。

同步内容与合并规则（与安卓端 `SyncMerge` 完全一致，满足幂等/交换/结合，重复同步不会重复计分钟或丢记录）：

- 复习记录：同一张卡以 `lastReviewAt` 较晚的一次为准；
- 每日学习量：按（设备、日期、科目）取较大值，各设备分别保留、统计时相加；
- 打卡：按日期取并集；28 天计划：以 `updatedAt` 较晚的为准；28 天计划**步骤进度**（`steps`）：以计划 `updatedAt` 为截断点，忽略早于该时间的旧步骤，同一步骤合并开始时间取早、完成时间取晚、快照卡 ID 去重排序，按步骤号排序（与安卓 `SyncMerge` v2 完全一致）；
- 只同步学习进度，不含卡片内容库；百度授权凭证只保存在本机应用的私有 UserDefaults 中，不写日志、不进同步文件。

---

## 四、有 Mac 时用 Xcode 安装（可选，能得到桌面独立图标）

在一台装有 **Xcode 16 或更新版本**的 Mac 上：

1. 把整个 `LvjianIOS` 文件夹拷到 Mac。
2. 填好 `LvjianIOS/Lvjian.swiftpm/Resources/Secrets.plist`（同第二节第 1 步）。
3. 双击 `Lvjian.xcodeproj` → 选中 **Lvjian** → **Signing & Capabilities** → **Team** 选你的 Apple ID（免费 Personal Team 签名 7 天有效；付费账号 1 年）。若提示 Bundle ID 被占用，把 `com.lvjian.fabei.ios` 改成任意唯一值。
4. iPad 用数据线连 Mac 并点「信任」；iPad 打开 **设置 → 隐私与安全性 → 开发者模式** 后重启确认。
5. Xcode 顶部设备选你的 iPad → 点 ▶ Run；首次运行后到 iPad **设置 → 通用 → VPN 与设备管理** 信任你的 Apple ID。

> 免费 Apple ID：App 每 7 天过期打不开，连 Mac 重新点一次 Run 即可，学习记录不丢。
> 也可以在 Mac 上用 Xcode 打开 `Lvjian.swiftpm`（File → Open）直接运行，与 Xcode 工程等价。

---

## 五、没有 Mac 但想要桌面独立图标（可选，云端编译 + Windows 侧载）

`Lvjian.xcodeproj` 配了 GitHub Actions 流水线 `.github/workflows/build-ipa.yml`：

1. 把 `LvjianIOS` 文件夹里的内容作为一个仓库推到 GitHub（公开仓库用 Action 免费）。
2. 仓库 **Actions** → `build-unsigned-ipa` → **Run workflow**；等 3–6 分钟，在该次运行页底部下载 **Artifacts → Lvjian-unsigned-ipa**，解压得到 `Lvjian-unsigned.ipa`。
   - 编译失败时把日志里的 `error:` 行发我。
3. Windows 上安装 **Apple 设备**（或 iTunes）和 **Sideloadly**：用数据线连 iPad → Sideloadly 里选这个 IPA、填你的 Apple ID（免费账号）→ Start；iPad 首次需在 **设置 → 通用 → VPN 与设备管理** 信任该 Apple ID。
4. 免费 Apple ID 每 7 天要重新用 Sideloadly 签一次（学习记录不丢）；付费开发者账号（$99/年）则一年一次。

---

## 六、常见问题

- **Swift Playgrounds 里点 ▶ 后提示「数据导入失败」**：说明内置校验器认为 `cards_v1.json` / `framework_v1.json` 有问题或资源没找对；把页面上的具体报错发我。
- **Swift Playgrounds 找不到 `Lvjian.swiftpm`**：确认它是文件夹而不是把 `.swiftpm` 改成了 `.zip`；用 Swift Playgrounds 的「位置/浏览」逐级点进去，或把文件夹放到 iCloud 云盘。
- **`未配置百度网盘凭证`**：正常，说明 Secrets.plist 没填或仍为空；同步页会提示。
- **签名类报错（仅 Xcode / 侧载时）**：`Failed to register bundle identifier` → 换 Bundle ID；`Untrusted Developer` → 去 iPad 设置里信任证书。

---

## 七、与安卓版的对应关系（便于对照排查）

| 安卓（Kotlin） | iPad（Swift） |
| --- | --- |
| `AppViewModel.kt` | `AppModel.swift` |
| `domain/*.kt`（Plan / Scoring / Calendar / ReviewScheduler / Mastery / SyncModels / SyncMerge） | `Domain/*.swift` 同名规则 |
| Room（`AppDatabase` / `Entities`） | `Data/Persistence.swift` → `Application Support/Lvjian/state.json` |
| DataStore（`SettingsStore`） | `Data/Settings.swift` → `UserDefaults`（键名一致） |
| `data/sync/BaiduNetdiskClient.kt` + `SyncManager.kt` | `Sync/BaiduNetdiskClient.swift` + `AppModel.performSync()` |
| `ui/theme/LvjianColors.kt` | `UI/Theme.swift`（脚本从 Kotlin 色值生成，213 个颜色字段一一对应） |
| `ui/screens/*.kt` | `UI/*View.swift`（同名屏幕） |
| `assets/cards_v1.json`、`framework_v1.json` | `Lvjian.swiftpm/Resources/` 同一份文件（校验规则也一致） |
| `BuildConfig.BAIDU_*`（`local.properties`） | `Lvjian.swiftpm/Resources/Secrets.plist`（自己填） |

版本号：Marketing Version `1.2.0`，Build `5`（与安卓 v1.2.0 / versionCode 5 对齐；同步快照里写的 `appVersion` 为 `1.2.0-ios`，不影响合并）。

### 安卓 v1.2.0 → iPad 版同步记录（2026-12）

- **自适应 28 天计划**（`Domain/AdaptivePlan.swift` + `AppModel.rebuildDerived/advanceSteps`）：
  - 计划不再按自然日硬推进，而是按「步骤」推进（步骤 1–28 对应原计划 D1–D28，存于 `state.json` 的 `steps`，对应安卓 `plan_step` 表）；每步记录开始/完成时间与错点快照。
  - 普通步骤完成条件：该步范围内所有卡片在步骤开始后都复习过（`lastReviewAt > startedAt`）；D21 错点日：冻结快照里的 ★/△ 错点全部清空；D28 结课自测：步骤开始后覆盖 ≥ 60 张（不足 60 张则覆盖全部）卡片。
  - 背完一步自动进入下一步（`commitReview` / `markKnown` / 计划变更 / 同步应用后都会滚动推进）；没背完的范围自动顺延到今天，提前背完可提前进入下一步；`freeMode` = 28 步全部完成。
  - 近 7 个自然日的实际速度估算「今日建议约 N 张」与预计完成日（ETA）；与原基准日 `startDate + 27 + max(offsetDays, 0)` 对比给出提前/落后天数。
  - 旧数据自动迁移：`state.json` 的 schema 2（无 `steps`）读取后按「最早仍有未学卡的范围」初始化步骤，学习记录不丢。
- **界面**：今日页新增「动态计划」卡（提前/落后、今日建议张数、预计完成日、本步完成条数、已走完天数）；主任务卡进度文案区分「今日已完成 / 错点已清 / 结课自测 / 本步已完成」；首页任务笺同步；设置页新增 ETA 说明，计划说明与按钮文案改为「从今天重新开始」「基准顺延 1 天」；统计页改为「今日已学 · N 条」；「更多功能」菜单加高并新增「百度网盘同步」入口（显示授权与最近同步时间）。
- **同步协议**：`SyncSnapshot` 升到 schema v2，新增 `steps: [PlanStepSync]`；与安卓 v1.2.0 双向兼容（旧版客户端读到 v2 文件会忽略 `steps` 字段，不会报错）。
- **版本号**：`AppInfo` / `Package.swift`（displayVersion 1.2.0、bundleVersion 5）/ `Lvjian.xcodeproj`（MARKETING_VERSION 1.2.0、CURRENT_PROJECT_VERSION 5）。

> 更新方法：把新的 `Lvjian.swiftpm` 文件夹整体覆盖到 iPad 上原来的位置（先删掉旧文件夹，或解压覆盖），再在 Swift Playgrounds 里点 ▶；旧的 `state.json` 会自动升级为 schema 3，学习记录保留。
