# Changelog

本文件记录**金花助手 (Jinhua Assistant)** 的所有重要版本变更。

格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范，版本号管理遵循 [语义化版本 2.0.0 (SemVer)](https://semver.org/lang/zh-CN/) 及项目确立的三阶段发布流转规范（`Pre -> RC -> Release`）。

## [Unreleased]

## [3.1.0] - 2026-12-27

金花助手 **`v3.1.0` 正式版**（课表动态隐藏无课周末、独立「设置与关于」分层抽屉、移动端轻量触觉反馈、长列表渲染性能与底层稳定性深度收口、双端发版前全自动 QA 套件与 CI 红线门禁加固）！汇总自 `v3.0.0` 以来经过 `v3.1.0-pre1`、`v3.1.0-rc1` 及 PR #51 的全部核心交付，正式面向 Android 与 Windows 双端发布。

### ✨ Highlights（核心体验与交互升级）
- **课表动态隐藏无课周末**：`autoHideEmptyWeekend` 默认开启，支持 5/6/7 列智能收起并联动「仅本周 / 所有周」视图，显著拓宽工作日课程卡片宽度；2 节以上大卡片放宽教室信息至 2 行显示。
- **右上角菜单分层瘦身与独立「设置与关于」底部抽屉**：新增三态自适应 `AppSettingsSheet`（液态玻璃 / 减弱透明 / 经典 Material 3），高频操作保留顶栏菜单，全局外观、交互、课表与诊断合规统一收拢至设置抽屉；桌面端 / Web 端自动隐藏仅适用于移动端的触觉震动开关，并同步更新双风格引导弹窗与说明文案。
- **移动端轻量触觉反馈**：接入 `HapticFeedback`（默认开启、支持随时在设置中开关，桌面端自动跳过），覆盖底栏切换、左右滑周、周次微调、学期切换与设置开关。
- **成绩 / 考试长列表与毛玻璃滑动帧率优化**：成绩页顶部渐变 GPA 卡片去除冗余实时着色器外层，成绩与考试长列表引入 `RepaintBoundary` 隔离、`ScrollCacheExtent.pixels(600)` 预缓冲与轻量阴影参数，并新增 120 条成绩 / 60 条考试高速甩动压测用例。

### 🛡️ Stability, Privacy & UX Polish（稳定性、隐私与细节收口）
- **缺失 GPA 哨兵展示修复**：教务缺失 GPA 哨兵值 `-1.0` 统一展示为 `绩点: --`，官方明确 `0.0` 绩点正常保留显示。
- **全站统一避让底栏提示组件 (`showAdaptiveSnackBar`)**：在三大主页、设置抽屉、日历导出、诊断、周次选择与解密错误等界面统一替换原生 `SnackBar`，避免从经典样式切回液态玻璃时悬浮底栏被提示条短暂遮挡。
- **Android 液态玻璃着色器预热加固**：运行时从经典样式或减弱透明切回液态玻璃时自动执行幂等单飞预热着色器，消除首帧白闪并在失败时允许安全重试。
- **强智同步脚本与 WebView 生命周期守卫**：前置 `originGuardJs` 最小桥接初始化，消除非受信任来源拦截时静默丢包导致的 35 秒超时；为 `fetchHtmlWithMetaAsync` 的响应体读取（`resp.text()`）补齐单步超时与外部中止保护；为 `WebViewPlatformAdapter.executeScript` / `executeBridgeScript` 补齐未初始化与已销毁守卫，优化 `WebViewLoginScreen.dispose()` 销毁顺序。
- **只读计算缓存与内存态一致性**：为 `GradesProvider`（`availableSemesters` / `filteredGrades` / `summary` / `overallSummary`）与 `ExamsProvider`（按时间桶与数据版本缓存排序列表、`upcomingCount` 与 `hasExams`）引入只读计算缓存；统一撤回授权后 `ScheduleProvider` 的「仅本周」内存默认值（`true`），并在前置清空异常但 `prefs.clear()` 成功时兜底清空内存态与诊断遥测。
- **Release 日志隐私防泄漏加固**：在存储、加密与法律合规服务中收紧 `debugPrint` 异常输出，Release 构建仅输出安全错误类型而不打印异常原文或本机文件路径。
- **`.ics` 日历导出规范化**：修复重复事件去重 UID 后缀拼接在 `@xaut.assistant` 之后的问题，严格符合 RFC 5545 规范，并完善考试导出说明文案。

### 🔧 Dependencies, CI/CD & Automated QA（依赖升级、CI 门禁与双端自动验收）
- **依赖升级与锁文件同步**：升级 `liquid_glass_widgets ^1.33.0`、`flutter_markdown_plus ^1.1.0`、`provider ^6.1.6`、`path_provider ^2.1.7` 与 `parser_test/jsdom ^31.3.0`，同步 `xaut_app/pubspec.lock`（含 `integration_test` 传递依赖）。
- **双端发版前全自动 QA 套件 (`scripts/qa/` & `integration_test/`)**：新增 Android AVD 5 场景 E2E 集成测试与参数化 Android AVD / VMware Win11 纯净快照零污染自动验收编排；本轮一并修复 Android E2E 结束后截屏前自动重编并覆盖安装 `lib/main.dart` 入口 Debug APK，避免停留在测试包启动页。
- **CI 最小权限与双端产物红线门禁**：收紧 `.github/workflows/ci_cd.yml` 默认权限为 `contents: read`（仅 `publish_release` 授予 `contents: write`）；新增 Python QA 单测门禁、Android Release APK 纯 `arm64-v8a` 原生库机械校验及 Windows 绿色包产物红线校验门禁。
- **本轮本地实测门禁数据**：`Flutter 3.50.1` / `Dart 3.14.0` 与 `Node 24` 环境下，Node 24 解析器回归测试 **50 项**、Flutter 全量单元/组件测试 **233 项** 全部通过，代码行覆盖率 **`88.20%`**（5592/6340），Python QA 脚本单测 **22 项** 全通，`dart analyze --fatal-infos` 零告警。

> 完整迭代细节详见下方 `3.1.0-rc1` 与 `3.1.0-pre1` 变更记录。

## [3.1.0-rc1] - 2026-12-27

金花助手 **`v3.1.0-rc1`**（候选发布版 · 界面体验与底层稳定性收口、双端发版前全自动 QA 体系与 CI 纯 `arm64-v8a` 校验门禁），汇总自 `v3.1.0-pre1` 以来的全部 5 批合并改动（PR #45 ~ #49）。

### Fixed（界面体验与底层稳定性收口，PR #45、#48）
- 修复成绩列表卡片将教务缺失 GPA 哨兵值直接展示为 `-1.0` 的问题，现统一清晰展示为 `绩点: --`（官方明确 `0.0` 绩点正常保留显示）；
- 修复从「经典样式」切回「液态玻璃」时顶部/底部提示 `SnackBar` 未避让悬浮底栏导致短暂遮挡底部「成绩」标签点击的问题；
- 修复强智同步注入脚本在非受信任来源触发 `originGuardJs` 拦截时，`postToFlutter` 因 `taskState` / `reqId` 尚未初始化而静默丢包导致 35 秒等待超时的问题，前置最小桥接初始化实现立即报错返回；
- 为 `WebViewPlatformAdapter.executeScript` / `executeBridgeScript` 补齐未初始化与已销毁守卫，并优化 `WebViewLoginScreen.dispose()` 销毁顺序；
- 统一撤回授权后 `ScheduleProvider` 的「仅本周」内存默认值与冷启动默认一致（`true`）；
- 为 `GradesProvider` 增加 `availableSemesters` / `filteredGrades` / `summary` / `overallSummary` 只读计算缓存，减少界面重建时的重复排序与聚合开销。

### Engineering & Automated QA（双端发版前全自动 QA 体系与 CI 红线守护，PR #46 ~ #49）
- 新增跨端发版前 E2E 集成测试套件（`xaut_app/integration_test/pre_release_e2e_test.dart`，覆盖法律门禁与风格引导、无课周末 5/6/7 列收起、设置抽屉与双风格往返切换、120 条成绩 + 60 条考试高速滚动压测、日历导出/诊断/撤回闭环）与参数化 Android AVD / Windows 纯净虚拟机自动化编排脚本（`scripts/qa/`）；
- 调整 `xaut_app/android/app/build.gradle.kts` 仅在 Release 构建中剔除非 `arm64-v8a` ABI（支持 `x86_64` Debug AVD 自动化调试），并在 `.github/workflows/ci_cd.yml` 增加 Release APK 纯 `arm64-v8a` 原生库机械校验门禁，永久保障正式分发包纯 `arm64-v8a` 精简形态；
- 全量门禁在 `Flutter 3.50.1` / `Dart 3.14.0` 与 `Node 24` 下通过，并在实机 Android AVD 与纯净 Win11 虚拟机完成全链路双端自动验收：Node 24 解析器回归测试 **50 项**、Flutter 全量单元/组件测试 **230 项** 全绿通过，代码行覆盖率 **`88.05%`**（5550/6303），Python QA 脚本单测 **18 项** 全通，`dart analyze --fatal-infos` 零告警。

## [3.1.0-pre1] - 2026-12-25

金花助手 **`v3.1.0-pre1`**（开发预览版 · 课表动态隐藏无课周末、设置抽屉分层瘦身、移动端触觉反馈、长列表帧率优化、质量稳定性加固与依赖升级），汇总自 `v3.0.0` 以来的全部 3 批合并改动（PR #43、PR #42、PR #41）。

### Added & Improved（核心体验升级，PR #43）
- **课表动态隐藏无课周末**：`autoHideEmptyWeekend` 默认开启，支持 5/6/7 列智能收起并联动「仅本周 / 所有周」视图；2 节以上课程卡片放宽教室 2 行显示，显著拓宽工作日卡片宽度。
- **右上角菜单分层瘦身与独立「设置与关于」底部抽屉**：新增 `AppSettingsSheet`（液态玻璃 / 减弱透明 / 经典 Material 3 三态自适应），高频操作保留顶栏菜单，全局外观 / 交互 / 课表 / 诊断与合规收拢至设置抽屉，并适度放宽菜单宽度消除截断。
- **移动端轻量触觉反馈**：接入 `HapticFeedback`（默认开启、支持在设置中开关，桌面端自动跳过），覆盖底栏切换、左右滑周、周次微调、学期切换与设置开关。
- **长列表与毛玻璃滑动帧率优化**：成绩页顶部渐变 GPA 卡片去除冗余实时着色器外层，成绩与考试长列表引入 `RepaintBoundary` 隔离、`ScrollCacheExtent.pixels(600)` 预缓冲与轻量阴影参数，并新增 120 条成绩 / 60 条考试高速甩动压测用例。

### Fixed（质量与稳定性加固，PR #42）
- Android 运行时从经典样式或减弱透明切回液态玻璃时自动幂等单飞预热着色器，消除首帧白闪。
- 修复强智同步脚本 `fetchHtmlWithMetaAsync` 读取响应体（`resp.text()`）脱离单步超时与外部中止保护的问题。
- 修复撤回授权前置清空异常但 `prefs.clear()` 成功时内存态与诊断遥测未兜底清空的边界缺陷。
- 修复 `.ics` 日历导出重复事件去重 UID 后缀拼接在 `@xaut.assistant` 之后的问题，符合 RFC 5545 规范。
- 优化日历导出弹窗考试说明文案，清晰标明包含校区与考场教室。

### Dependencies & Quality（依赖升级与测试，PR #41 ~ #43）
- 升级 `liquid_glass_widgets` 至 `^1.33.0`、`flutter_markdown_plus` 至 `^1.1.0`、`provider` 至 `^6.1.6`、`path_provider` 至 `^2.1.7`、`parser_test/jsdom` 至 `^31.3.0`。
- 全量门禁在 `Flutter 3.50.1` / `Dart 3.14.0` 与 `Node 24` 下通过：Node 24 解析器回归测试 **39 项**、Flutter 全量单元/组件测试 **223 项** 全绿通过，代码行覆盖率 **`87.86%`**（5506/6267），`dart analyze --fatal-infos` 零告警。

## [3.0.0] - 2026-12-02

金花助手 **`v3.0.0` 正式版**（跨代视觉重构 · 液态玻璃 / 经典 Material 3 双界面风格自由切换、Windows 极速冷启动、未评教成绩拦截精准识别与 `Flutter 3.50.1` 工具链升级）！历经 `pre1` ~ `pre4` 与 `rc1` ~ `rc2` 六轮预览与候选打磨，正式面向 Android 与 Windows 双端发布。

### ✨ Highlights（核心新特性）
- **全新 Liquid Glass 液态玻璃视觉体系 & 全站视觉闭环**：
  - 引入 `liquid_glass_widgets 1.24.0`（MIT），全面焕新主页、课表、成绩、考试、法律门禁、教务同步容器与全站 22 处弹窗（WebView `PlatformView` 顶层弹窗自动启用高对比实心超椭圆表面，杜绝 Windows WebView2 空洞与 Android Impeller 闪烁）；
  - 完整适配浅色 / 深色模式及 300dp 极窄屏高字体缩放，零渲染溢出。
- **液态玻璃 / 经典 Material 3 双界面风格自由选择 & 首次/更新引导**：
  - 全新安装（完成法律门禁签署进入主页后）或从旧版本（如 `v2.4.x`）升级后首次进入主页，均提供一次直观的「选择你喜欢的界面风格」引导弹窗；
  - 可在**液态玻璃（新）**与**经典样式（Material 3 原 UI）**之间自由选择，并随时在三大主页右上角「更多操作」菜单中无损原地切换（不丢失当前 Tab 与路由栈，经典模式保留完整原生 `Scaffold` / `AppBar` / 贴底 `NavigationBar` 与清爽卡片布局）；
  - 液态玻璃模式下额外提供可选无障碍 / 低配机开关**「减弱透明与动态模糊」**（高对比实心表面 + 零自定义片段着色器模式），撤回法律授权时所有外观偏好同步清空。
- **强智教务「教学评价未完成」成绩拦截精准识别与历史缓存保护**：
  - 新增 `detectQiangZhiEvaluationRequired(...)` 与 `SyncModuleStatus.evaluationRequired`，精准覆盖西理工教务 302 `/xspj/` 跳转、未评教 `alert(...)` 弹窗、`#dataList` 提示行与正文拦截提示（严格防侧边栏常驻链接误判）；
  - 本学期未评教导致无法查询成绩时，**严格保留本地历史成绩缓存、绝不误清空**，并在同步弹窗、成绩空态页与诊断摘要中给出清晰提示。

### ⚡ Performance & Stability（性能与稳定性）
- **Windows 桌面端冷启动极速优化**：
  - Windows / Linux 桌面端及经典样式 / 减弱透明模式下跳过启动前阻塞式 GLSL 着色器预编译，桌面端默认采用零自定义片段着色器的硬件磨砂玻璃主题 `GlassThemeData.minimal()`；Android 移动端采用首帧外非阻塞异步预热；
  - 全站 `GlassScaffold` 显式关闭冗余全屏离屏采样，首页 `IndexedStack` 启用 Tab 按需懒挂载，显著缩短冷启动出窗时间。
- **路由栈稳定与状态一致性加固**：
  - 固定 `LiquidGlassWidgets.wrap(...)` 为 `MaterialApp` 外层静态结构，彻底消除 Android 端切换外观开关时重建 `MaterialApp` / 退回法律门禁的隐患；
  - 撤回授权仅在磁盘偏好确认清空后重置 `AppearanceProvider` 内存态，保持磁盘优先状态一致性。

### 🔧 Toolchain & Quality（工具链与质量门禁）
- **全面升级至 `Flutter 3.50.1` / `Dart 3.14.0`、`Node 24`、`JDK 21` / `AGP 9.3.1` / `Gradle 9.5.0` / `Kotlin 2.4.20`** 与 `liquid_glass_widgets ^1.24.0`；
- **自动化测试与覆盖率门禁再上台阶**：CI 最低行覆盖率门禁由 `75%` 提升至 **`80%`**；Node 24 解析器回归测试 **36 项** + Flutter 全量单元/组件测试 **214 项** 全绿通过，代码行覆盖率 **`87.21%`**，`dart analyze --fatal-infos` 零告警。

> 完整迭代细节详见下方 `3.0.0-pre1` ~ `3.0.0-rc2` 各阶段变更记录。

## [3.0.0-rc2] - 2026-12-01

金花助手 `v3.0.0-rc2`（候选发布版 · 液态玻璃 / 经典 Material 3 双界面风格自由选择与首次/更新引导）！本版本新增「液态玻璃（新）」与「经典样式（Material 3 原 UI）」双风格自适应支持，首次安装或旧版本升级后提供一次性界面风格选择，并支持随时在菜单中无损切换。

### Added & Improved
- **首次安装 / 版本更新后界面风格引导选择 (`UiStylePickerDialog` & `HomeScreen`)**：
  - 在 `AppearanceProvider` 新增 `AppUiStyle { liquidGlass, classicMaterial }` 与持久化键 `jinhua_ui_style_v1`（撤回法律授权时同步重置）；
  - 全新安装仍严格先完成 `LegalGateScreen` 知情同意，进入主页首帧后自动弹出一次「选择你喜欢的界面风格」引导弹窗（附迷你界面结构预览对比卡）；从旧版（如 `v2.4.x` / `v3.0.0-rc1`）升级的老用户首次进入主页同样精准触发一次选择，选完后不再重复打扰；
  - 三大主页右上角「更多操作」菜单新增「切换界面风格」入口，支持随时原地切换且不丢失当前 Tab 或路由栈（经典模式下自动隐藏仅适用于液态玻璃的「减弱透明与动态模糊」开关）。
- **薄壳自适应双风格组件 (`liquid_glass_chrome.dart`、三主页与课表控件)**：
  - 新增 `AdaptivePageScaffold`、`AdaptiveGlassCard` 与 `AdaptiveMenuEntry`，在不复制任何业务页面代码的前提下，使经典模式完整回归原生 Material 3 `Scaffold` + `AppBar` + 贴底 `NavigationBar`、`PopupMenuButton`、`showModalBottomSheet`、圆角 `Dialog` 与清爽卡片布局，并自动将顶部/底部悬浮留白归零；
  - 经典模式下启动直接跳过 `LiquidGlassWidgets.initialize()` 着色器预热，进一步降低冷启动与渲染开销。

### Tests
- 在 `liquid_glass_ui_test.dart` 新增首次安装/升级引导全链路 Android 回归测试与经典 Material 3 窄屏高缩放（`300dp @ 1.4x`）/ 深色宽屏桌面回归测试（并补充 `rootBundle.clear()` 消除跨测试资产缓存干扰）；
- 全量门禁在 `Flutter 3.50.1` / `Dart 3.14.0` 与 `Node 24` 下通过（Node 解析器回归测试 **36 项** + Flutter 全量单测 **214 项** 全绿，代码行覆盖率 **`87.21%`**）。

## [3.0.0-rc1] - 2026-12-01

金花助手 `v3.0.0-rc1`（候选发布版 · 减弱透明路由栈稳定修复、`liquid_glass_widgets 1.24.0` 与 `Flutter 3.50.1` 工具链升级）！本版本修复 Android 端首次同意法律门禁后切换「减弱透明与动态模糊」导致界面重置回法律门禁的回归缺陷，并将底层工具链与液态玻璃引擎统一升级至最新稳定版，进入 `v3.0.0` 正式发布前的 RC 候选验收阶段。

### Fixed
- **修复切换「减弱透明与动态模糊」触发 `MaterialApp` 重建并退回法律门禁 (`main.dart`)**：
  - 将 `LiquidGlassWidgets.wrap(adaptiveQuality: !_isDesktopShaderFreePlatform, ...)` 固定在 `MaterialApp` 外层为静态结构，杜绝 Android 端切换开关时 `adaptiveQuality` 翻转引起 `GlassAdaptiveScope` 挂载/卸载并销毁整棵 `Navigator` 路由栈；
  - 将 `Consumer<AppearanceProvider>` 下移至 `MaterialApp.builder` 内并透传 `child`，通过 `GlassAccessibilityScope` 与 `GlassTheme` 在原地动态切换 `GlassThemeData.minimal()` 与高对比实心表面，确保切换后路由栈、当前 Tab 与页面状态零丢失。
- **消除加密集成单测偶发 Base64 碰撞 (`app_crypto_service_test.dart`)**：
  - 将 `ExamsProvider encrypts exams at rest` 中遗留的 3 字符短串断言替换为对真实明文字段 `MATH201` 与 `教5-101` 的密文不可见校验。

### Changed & Upgraded
- **升级液态玻璃引擎 `liquid_glass_widgets`：`1.21.0` → `1.24.0`**（同步刷新兼容传递依赖）：
  - 获益 `1.24.0` 对 `GlassQuality.minimal` 覆盖层（`GlassDialog`、`GlassMenu`、`GlassModalSheet` 等）新增的最小对比度与模糊下限，显著改善 Windows 端及「减弱透明与动态模糊」模式下的弹窗清晰度；
  - 获益 `1.23.0` 非阻塞异步预热首屏着色器自动刷新、CoreAnimation 校准 `glassFace` 深/浅色光学模型、`GlassTabBar`/`GlassSegmentedControl` 原生 iOS 26/27 抬升透镜折射，以及 `1.24.0` 覆盖层满霜快速路径与 2-copy Hoisted `GlassBackdropGroup` 渲染性能优化。
- **升级工具链至 `Flutter 3.50.1` / `Dart 3.14.0`**（同步更新 `.github/workflows/ci_cd.yml`、`xaut_app/pubspec.yaml`、`README.md`、`CONTRIBUTING.md`，并将 Android 构建链升级至 `JDK 21` / `AGP 9.3.1` / `Gradle 9.5.0` / `Kotlin 2.4.20`）：
  - 因上游 `liquid_glass_widgets 1.24.0` 与 `flutter_markdown_plus 1.0.12` 尚未迁出 SDK `flutter/material.dart` / `flutter/cupertino.dart`，对应用内 `import 'package:flutter/material.dart';` 导入行做定向 `// ignore: deprecated_member_use` 标注，在保持全部其余 API 严格弃用检查（`dart analyze --fatal-infos`）的同时平稳兼容 Flutter 3.50。

### Tests
- 在 `liquid_glass_ui_test.dart` 新增 Android 平台回归测试：验证 `XautApp(isLegalAccepted: false)` 经 `pushReplacement(HomeScreen)` 切至成绩 Tab 后反复切换「减弱透明与动态模糊」，绝不退回 `LegalGateScreen` 且 Tab 与主题状态均原地生效；
- 全量门禁在 `Flutter 3.50.1` / `Dart 3.14.0` 与 `Node 24` 下通过（Node 解析器回归测试 **36 项** + Flutter 全量单测 **212 项** 全绿，覆盖率门禁 `>= 80%`）。

## [3.0.0-pre4] - 2026-12-01

金花助手 `v3.0.0-pre4`（开发预览版 · 强智教务「教学评价未完成」成绩拦截精准识别与历史缓存保护）！本版本修复本学期未完成教学评价（评教）时拉取成绩被误判为「无成绩」并清空本地旧缓存的问题。

### Fixed & Improved (Teaching Evaluation Lock Handling)
- **强智教务未评教拦截精准检测 (`qiangzhi_parser.js` & `SyncScriptBuilder`)**：
  - 新增 `detectQiangZhiEvaluationRequired(...)`，覆盖西理工强智教务 4 类未评教拦截特征：302 跳转至 `/xspj/` 或 `/jxpj/` 评教路由、页面/子 iframe `<script>` 内的未评教 `alert(...)` 提示（如 `2026-2027-1 评教未完成，不能查询成绩！`）、成绩表 `#dataList` 评教提示行以及去除侧边栏导航链接后的正文拦截提示（严格避免左侧常驻「教学评价」菜单误判）；
  - 新增 `fetchHtmlWithMetaAsync` 捕获最终响应 URL；一键全量同步在 `cjcx_list` 返回空结果且无提示时自动追加探测入口页 `/jsxsd/kscj/cjcx_query`。
- **五态同步状态机与历史成绩缓存保护 (`SyncModuleStatus`、`WebViewSyncCoordinator` & `GradesScreen`)**：
  - 新增 `SyncModuleStatus.evaluationRequired`（`'evaluation_required'`），命中未评教拦截时**严格保留本地历史成绩缓存、绝不误清空**；
  - 一键全量同步汇总弹窗、单页成绩同步弹窗与客户端诊断摘要新增专属「教学评价未完成 / 需先评教」状态提示（附教务提示原文），成绩页空态卡片同步补充评教提醒。

### Tests
- 在 `parser_test/parser.test.js` 新增 4 项未评教检测与防误判回归测试（Node 24 解析器测试扩充至 **36 项** 全通）；
- 在 `webview_sync_and_bridge_test.dart` 新增 `evaluation_required` 反序列化、一键同步与单页成绩同步保缓存及弹窗提示验证（Flutter 全量单测扩充至 **211 项** 全通，行覆盖率 **`86.52%`**）。

## [3.0.0-pre3] - 2026-11-27

金花助手 `v3.0.0-pre3`（开发预览版 · Windows 冷启动极速优化与撤回授权外观状态一致性修复）！本版本精准修复 `v3.0.0-pre1/pre2` 在 Windows 桌面端冷启动明显变慢的问题，消除启动阻塞着色器编译与多余的离屏采样开销，使 Windows 端恢复秒级出窗体验。

### Performance & Fixed
- **Windows 端冷启动极速优化 (`main.dart`、`HomeScreen` & 三大主页)**：
  - **解除启动前阻塞式 GLSL 着色器预编译**：Windows / Linux 桌面端（及已开启「减弱透明与动态模糊」时）跳过 `LiquidGlassWidgets.initialize()`，并默认切换至零自定义片段着色器的硬件磨砂玻璃主题 `GlassThemeData.minimal()`（保留通透磨砂观感，彻底消除 ANGLE/Direct3D 11 首次 HLSL 编译卡顿；开启「减弱透明与动态模糊」时仍可进一步切至高对比实心表面）；Android 移动端改为首帧外非阻塞异步预热，并并行读取启动偏好；
  - **关闭全屏离屏背景采样**：在 `HomeScreen` 与 `ScheduleScreen`、`GradesScreen`、`ExamsScreen` 的 `GlassScaffold` 中显式设置 `enableBackgroundSampling: false`，消除冷启动首帧 4 处冗余全屏 `RepaintBoundary` + `toImage()` GPU 离屏回读；
  - **首页 Tab 按需懒挂载**：`HomeScreen` 的 `IndexedStack` 首帧仅构建当前选中的课表页（Tab 0），点击成绩/考试页后再按需挂载并常驻保留滚动状态，显著缩减 Windows 第一帧出窗耗时。
- **撤回授权外观偏好状态一致性修复 (`LegalGateScreen`)**：
  - 将 `appearance?.resetToDefault()` 移至 `await LegalService.revokeAndClearAll()` 返回之后，仅在 `cleanupResult.prefsCleared == true`（磁盘偏好确认清空）后重置内存态，保持磁盘优先状态一致性。

### Tests
- 在 `liquid_glass_ui_test.dart` 新增 Windows 平台启动优化与 Tab 首帧懒挂载回归测试（Flutter 全量单测扩充至 **209 项** 全通，Node 24 解析器测试保持 **31 项** 全通）。

## [3.0.0-pre2] - 2026-11-27

金花助手 `v3.0.0-pre2`（开发预览版 · 全站 Liquid Glass 视觉闭环、无障碍「减弱透明与动态模糊」开关与 `80%` 行覆盖率门禁）！本版本彻底消除 `v3.0.0-pre1` 的半程玻璃割裂与空态滚动截断瑕疵，完成全站弹窗、法律门禁与教务登录控制栏的视觉统一，并内置低配/护眼实心表面切换模式。

### Added & Changed (Full Liquid Glass Visual Closure & Accessibility)
- **通用液态玻璃弹窗容器 (`LiquidGlassDialog`) 与全站 22 处弹窗统一迁移**：
  - 在 [`liquid_glass_chrome.dart`](xaut_app/lib/widgets/glass/liquid_glass_chrome.dart) 新增通用 `LiquidGlassDialog`（内置可滚动内容区、自动折行 `Wrap` 操作区与窄屏高字号防溢出保护），并重构 `CourseDetailDialog` 复用该外壳；
  - 将日历导出（`CalendarExportDialog`）、诊断摘要（`DiagnosticsDialog`）、开学校准（`SemesterCalibrateDialog`）、密文重置（`DecryptionErrorView`）、法律撤回（`LegalRevokeDialogs`）及三大主页清空确认框全部迁移至液态玻璃视觉风格；
  - 针对挂在原生 WebView `PlatformView` 上方的 11 处教务同步与安全拦截弹窗（`WebViewLoginScreen`、`WebViewSyncDialogs`），提供 `useSolidSurface: true` 零背景采样高对比超椭圆表面，规避 Windows WebView2 空洞与 Android Impeller 纹理闪烁风险。
- **可选无障碍 / 低配机开关「减弱透明与动态模糊」 (`AppearanceProvider`)**：
  - 新增 [`appearance_provider.dart`](xaut_app/lib/providers/appearance_provider.dart) 持久化本地偏好（撤回法律授权时同步重置），在三大主页右上角「更多操作」菜单中提供一键切换入口；
  - 开启后全局切换至 `GlassThemeData.minimal()`（零自定义片段着色器）与 `GlassAccessibilityScope(reduceTransparency: true)`，同时将环境光幕、卡片与弹窗降级为高对比度实心表面，兼顾老旧核显 Windows 电脑与护眼需求。
- **空状态与错误页毛玻璃滚动穿透修复 (Scroll-Under Clearance)**：
  - 将 `ScheduleEmptyGuide` 与 `DecryptionErrorView` 的顶/底栏留白下沉至内部 `SingleChildScrollView.padding`，并升级错误页为 `LiquidGlassSurfaceCard`，移除三大主页外层硬裁剪 `Padding`，矮屏滚动时可平滑穿过顶底玻璃栏。
- **法律门禁与教务登录页视觉对齐 (`LegalGateScreen` & `WebViewLoginScreen`)**：
  - `LegalGateScreen` 与 `LegalMarkdownReader` 接入 `LiquidGlassBackdrop` 与 `LiquidGlassSurfaceCard` 表面，完整保留 `IndexedStack`、`Checkbox` 与矮屏/大字号滚动降级逻辑；
  - `WebViewLoginScreen`、`WebViewNavBar` 与 `WebViewBottomBar` 严格维持非重叠纵向布局（WebView 视口绝不被玻璃层遮挡），统一顶底控制栏底色、边框与按钮圆角风格。

### Tests & Quality Gates
- **日历导出弹窗与无障碍模式测试补强**：
  - 扩充 `calendar_export_dialog_test.dart`（覆盖 `preferExams` 回退、校准跳转、剪贴板复制、保存/分享成功与异常分支及 `useSolidSurface` 窄屏大字号渲染），将 `calendar_export_dialog.dart` 行覆盖率提升至 **`98%+`**；
  - 在 `liquid_glass_ui_test.dart` 新增「减弱透明与动态模糊」菜单切换、持久化与多页无异常渲染回归用例；
  - CI 与本地最低行覆盖率门禁由 `75.00%` 稳步上调至 **`80.00%`**（同步更新 `ci_cd.yml`、`CONTRIBUTING.md` 与 PR 模板）。

## [3.0.0-pre1] - 2026-11-27

金花助手 `v3.0.0-pre1`（开发预览版 · Liquid Glass 液态玻璃全新视觉体系重构、`WebViewLoginScreen` 可测性注入与覆盖率门禁上调至 `75%`）！本预览版开启 `v3.0` 视觉大版本演进，全面引入 `liquid_glass_widgets` 液态玻璃设计语言，重构三大主页面顶栏、悬浮导航栏、胶囊切周组件与核心弹窗浮层。

### Added & Changed (Liquid Glass UI Overhaul)
- **Liquid Glass 视觉设计体系落地 (`liquid_glass_widgets` & `liquid_glass_chrome.dart`)**：
  - 引入 `liquid_glass_widgets: ^1.21.0`（MIT 许可），新增统一玻璃拟态组件封装 [`liquid_glass_chrome.dart`](xaut_app/lib/widgets/glass/liquid_glass_chrome.dart)，在浅色与深色模式下保持高对比度清晰可读；
  - **主框架与底部悬浮导航 (`HomeScreen` & `main.dart`)**：将三 Tab 切换升级为液态玻璃悬浮导航容器，适配全局渐变画布与通透层次；
  - **三大核心业务页全面换装 (`ScheduleScreen`、`GradesScreen` & `ExamsScreen`)**：重构顶部操作栏、学业统计总览卡片、考试状态卡片与空态引导页（`ScheduleEmptyGuide`），在玻璃通透感与窄屏/大字号防溢出之间保持平衡；
  - **课表交互组件与核心浮层升级**：同步重构 `WeekSwitcherCapsule`、`WeekStatusBanner`、`SectionTimeline`、`WeekdayHeader`、`CourseCard`、`CourseDetailDialog` 与 `WeekSelectorSheet`。

### Tests & Quality Gates
- **Liquid Glass UI 自动化测试 (`liquid_glass_ui_test.dart`)**：
  - 新增液态玻璃主框架、课表/成绩/考试核心页面及浮层在浅/深色模式、窄屏高缩放（`300dp` + `1.5x` / `320dp` + `1.4x`）与宽屏桌面下的渲染与交互回归测试，并同步更新 `shell_and_banner_widgets_test.dart`；
  - Flutter 单元与组件测试扩充至 **202 项** 全部通过（行覆盖率 **`85.46%`**），Node 24 JSDOM 解析器回归测试保持 **31 项** 全通。
- **消除最后单点覆盖率洼地与门禁升级 (`WebViewLoginScreen` & CI)**：
  - 为 `WebViewLoginScreen` 新增 `@visibleForTesting` 构造注入钩子与 `webview_login_screen_test.dart`，将 CI 与本地最低行覆盖率门禁由 `65.00%` 上调至 **`75.00%`**；
- **第三方开源致谢更新**：
  - 在 `THIRD_PARTY_NOTICES.md` 与内置 `third_party_notices.md` 中补充 `liquid_glass_widgets`（MIT License）致谢条目（不构成合规条款权利义务变更，`LegalService.currentVersion` 保持不变）。

## [2.4.2] - 2026-11-20

金花助手 `v2.4.2`（课表顶栏视觉精简补丁版）发布！本版本精简课表页左上角导航标题文案，在窄屏与大字号场景下为周次胶囊及快捷按钮留出更充裕的操作空间。

### Changed
- **课表顶栏标题精简 (`ScheduleScreen`)**：
  - 将课表页左上角 `AppBar` 标题由「金花课表」精简为「课表」，视觉更清爽并优化窄屏顶栏空间分配。

### Tests
- **标题回归断言更新**：
  - 在 `v240_pre3_regression_test.dart` 补充 `ScheduleScreen` AppBar 标题为「课表」的断言，并将 `shell_and_banner_widgets_test.dart` 中底部 `NavigationBar` 的「课表」匹配收窄至导航栏作用域；
  - Flutter 全量单元与组件测试保持 **195 项** 全部通过（行覆盖率 **81.12%**），Node 24 解析器回归测试保持 **31 项** 全通。

## [2.4.1] - 2026-11-19

金花助手 `v2.4.1`（工程质量加固、解析脚本模块化瘦身与开源社区协作规范维护版）发布！本版本在不改变任何既有用户行为的前提下，完成强智注入脚本构建器职责拆分、补齐界面壳层与横幅组件自动化测试、升级 JS 解析测试依赖并完善开源社区协作指引。

### Refactored
- **强智教务注入脚本构建器模块化拆分 (`SyncScriptBuilder`)**：
  - 将原 835 行 `sync_script_builder.dart` 拆分为 3 个职责单一的模块：`SyncScriptFragments`（Origin 安全守卫、CAS 登录检测与跨端异步 Bridge / Fetch / 教学周回退运行时）、`ExamSyncScriptFragment`（考试跨 iframe 穿透拉取状态机）与精简后的 `SyncScriptBuilder`（372 行高层管线编排）；
  - 全面保留原有公共静态 API 与模板语义，同步精简 `parser_test/parser.test.js` 模板加载逻辑。

### Tests & Dependencies
- **核心 UI 壳层与组件测试补强 (`shell_and_banner_widgets_test.dart`)**：
  - 新增 5 组 Widget 测试，覆盖 `WebViewBottomBar`（URL 联动按钮文案、未初始化/同步中禁用与进度状态条）、`HomeScreen`（三 Tab 切换与 `AppLifecycleState.resumed` 跨周自动刷新）、`WeekStatusBanner`（未校准引导弹窗、非本周一键回到本周与本周自动收缩）以及 `CourseCard`（深色模式、非本周/本周子列、多课程 `+N` 叠层角标与详情弹窗）；
  - Flutter 单元与组件测试扩充至 **195 项** 全部通过，总行覆盖率由 `78.51%` 提升至 **81.12%**。
- **测试依赖维护**：
  - 升级 `parser_test` 的 `jsdom` 至 `31.0.1`（0 漏洞），Node 24 JSDOM 回归测试保持 **31 项** 全通。

### Documentation & Community
- **开源协作文档完善**：
  - 新增根目录 `CONTRIBUTING.md`（明确西理工业务红线、开发环境、本地门禁命令与 Widget 测试防死锁规范）与 `.github/PULL_REQUEST_TEMPLATE.md`（内置业务/隐私合规与门禁自查清单）。

## [2.4.0] - 2026-11-15

金花助手 `v2.4.0` 正式版发布！本版本围绕 **Fail-Closed 安全纵深防御、模型强契约解析隔离、WebView 异步销毁/登录态闭环、小屏与系统大字号全界面防溢出、Windows 单实例保护与工程防卡死体系** 完成全面升级与 4 轮预览/候选回归收敛。

### Security & Reliability (Fail-Closed)
- **AES-256-GCM 主密钥 Fail-Closed 一致性加固 (`AppCryptoService`)**：
  - 将安全存储读写异常与密钥格式异常统一收敛为 `CryptoKeyException`，确保透明明文迁移与密文读取路径均严格阻断故障降级。
- **JSON 结构损坏显式隔离 (`StorageService`、`ScheduleProvider`、`GradesProvider`、`ExamsProvider` & `DecryptionErrorView`)**：
  - 新增 `StorageFormatException` 与 `decodeJsonList()`，区分密钥/AEAD 鉴权失败（`hasDecryptionError`）与结构损坏（`hasDataFormatError`）；损坏重置改为按模块原子保护，消除界面冗余回调与未捕获异常。
- **Android 原生 Cookie 清理异步回调等待与 WebView 销毁守卫 (`MainActivity.kt`、`WebViewPlatformAdapter`、`WebViewLoginScreen` & `WebViewNavBar`)**：
  - 引入 `_isDisposed` 生命周期守卫与 `isInitialized` 交互拦截，全面阻止未就绪或已销毁期间的控制器写入与 `ValueNotifier` 异常；撤回清理严格等待 `removeAllCookies` 异步完成并核验目录删除结果。
- **一键全量同步 CAS 登录态前置识别 (`SyncScriptBuilder`)**：
  - `buildSyncAllInjectionScript()` 在发起异步请求前先执行 `checkAuth(document, null, currentUrl)`，停留在 CAS 登录页时立即返回 `not_logged_in` 并弹出未登录引导，同时完整清理任务注册表。
- **Windows 桌面端单实例互斥锁 (`windows/runner/main.cpp`)**：
  - 通过命名内核互斥体阻止多实例并发竞争配置与 WebView2 目录，二次启动自动唤醒并前置已有窗口。

### Fixed & UX
- **全场景窄屏/系统大字号防溢出收口**：
  - 修复 `DiagnosticsDialog` 报错遥测行、`WeekSelectorSheet` 头部按钮、`CalendarExportDialog` 标题与课前/考前提醒行（`300dp` + `1.5x` 字体缩放）、`LegalGateScreen` / `ScheduleScreen` / `GradesScreen` / `ExamsScreen` / `CourseDetailDialog` / `WebViewSyncDialogs` 等多处横向/纵向溢出与根导航误弹窗问题。
- **核心模型契约校验与解析隔离 (`Course`、`GradeItem`、`ExamItem` & `CourseScheduleParser`)**：
  - 修复 `GradeItem.fromJson` `'grade'` 别名读取丢失问题并移除不安全 `as` 强转；`Course.fromJson` 与 `deduplicateCourses()` 统一校验 `day`（`1..7`）、`startSection`（`1..13`）与 `stepCount`（`>= 1`）合法边界；`.ics` 日历导出补充 UID 确定性去重。

### Architecture, Build & Quality Gates
- **模块化拆分与实例级依赖注入**：拆分 `WebViewSyncDialogs` / `WebViewSyncCalibration`、`LegalMarkdownReader` / `LegalRevokeDialogs`、`CourseScheduleParser` 与 `DateTimeUtils`，核心服务与 `Provider` 均支持依赖注入隔离测试。
- **构建优化与防卡死质量门禁**：Android Release 启用 R8 代码混淆与资源收缩（`proguard-rules.pro`）；`analysis_options.yaml` 启用严格异步 lint 并实现 `dart analyze --fatal-infos` 零告警；配置 `dart_test.yaml`（`45s` 单用例超时）与 CI `timeout-minutes` 及 `>= 65%` 覆盖率门禁。
- **全量自动化验证**：Flutter 单元与组件测试扩充至 **190 项**（行覆盖率 **78.51%**），Node 24 JSDOM 解析器回归测试扩充至 **31 项**，全部通过。

## [2.4.0-rc1] - 2026-11-14

金花助手 `v2.4.0-rc1`（候选发布版 · 诊断弹窗报错遥测行手机端自适应换行、次级弹窗与页头窄屏/大字号防溢出收口、WebView 清理 Cookie 异步退页状态守卫）！

### Fixed
- **BUG-1 诊断弹窗模块遥测行报错标签窄屏防溢出 (`DiagnosticsDialog`)**：
  - 将 `DiagnosticsDialog._buildModuleTelemetryRow()` 右侧错误类别标签与状态徽章收口为右对齐 `Wrap` 容器，并为长错误类别文本与卡片标题补充 `TextOverflow.ellipsis` / `Expanded` 约束，确保在 320–360dp 手机屏幕与放大字号下出现 `MissingPluginException` / `StorageFormatException` / `CryptoKeyException` 时完整展示且无 `RenderFlex` 溢出。
- **BUG-2 次级弹窗与页头窄屏/系统大字号防溢出收口 (`CourseDetailDialog`、`WeekSelectorSheet`、`CalendarExportDialog`、`ExamsScreen` & `GradesScreen`)**：
  - 为 `CourseDetailDialog` 顶部状态标签及多课程重叠提示行、`CalendarExportDialog` 标题行、`ExamsScreen` 顶栏标题与 `GradesScreen` 学期学业表现卡片头部行分别补充 `Expanded` / `Flexible` 与 `TextOverflow.ellipsis` 约束；
  - 为 `WeekSelectorSheet` 头部增加 `LayoutBuilder` 与 `Wrap` 按钮布局，在窄屏或较大系统字号缩放（`> 1.15x`）时自动将「回到本周 / 校准开学日」按钮切换至标题下方折行排布，防止标题文案被过度挤压。
- **BUG-3 WebView 清理 Cookie 异步返回后已销毁状态读取防护 (`WebViewPlatformAdapter` & `WebViewLoginScreen`)**：
  - 将 `WebViewPlatformAdapter.isInitialized` 与 `isLoading` 改为校验 `!_isDisposed`，并在 `clearCookiesAndCache()` 异步步骤之间补齐 `_isDisposed` 早退检查；
  - 为 `WebViewLoginScreen._handleClearCookies()` 在 `await _adapter.clearCookiesAndCache()` 返回后补充 `if (!mounted || _adapter.isDisposed) return;` 守卫，消除异步清理期间关闭页面引发的已销毁状态访问风险。

## [2.4.0-pre3] - 2026-11-14

金花助手 `v2.4.0-pre3`（开发预览版 · WebView 未就绪/销毁竞态全链路防护、成绩别名回退与模型反序列化 `TypeError` 隔离、合规页脚与课表顶栏窄屏溢出修复）！

### Fixed
- **BUG-1 WebView 未初始化交互拦截与异步销毁竞态修复 (`WebViewPlatformAdapter`、`WebViewNavBar` & `WebViewLoginScreen`)**：
  - 为 `WebViewPlatformAdapter` 引入 `_isDisposed`（`isDisposed`）生命周期标志，在 `_initWindows()` 每次 `await` 恢复后、`catch` 状态回写前以及移动端代理回调中校验 `_isDisposed`（若在等待初始化完成期间页面已关闭，立即安全释放控制器并停止后续流订阅与 `ValueNotifier` 赋值），消除控制器/流泄漏与 `use-after-dispose` 异常；
  - `navigateTo()` 与 `reload()` 在 `_isDisposed || !isInitialized` 时安全提前返回，同时将顶部刷新按钮、`_handleClearCookies()` 后置跳转及 `WebViewNavBar(isInitialized: ...)` 快捷跳转 `ActionChip` 统一纳入 `!_adapter.isInitialized` 禁用与 `try/catch` 异常捕获保护。
- **BUG-2 `GradeItem.fromJson` `'grade'` 别名赋值修复与 `TypeError` 解析隔离 (`GradeItem`、`Course`、`ExamItem` & `SyncResultParser`)**：
  - 修复 `GradeItem.fromJson` 校验通过 `'grade'` 别名却在构造时仅读取 `'score'` 导致成绩被置空的语义缺陷（优先读取 `score`、缺失时回退读取 `grade`）；
  - 为 `Course.fromJson`、`GradeItem.fromJson`、`GradeSummary.fromJson` 与 `ExamItem.fromJson` 移除不安全 `as` 强转，对非法 `weeks` 类型统一抛出 `FormatException` 其余可选字段采用类型安全读取；
  - 在 `SyncResultParser._parseModelList<T>()` 同时隔离 `FormatException` 与 `TypeError`，为 `parseGradesResult()` 中 `GradeSummary.fromJson` 增加异常兜底，并将 `parseSyncAllResult()` 的 `data['error']` 改为 `?.toString()`。
- **BUG-3 合规存证页脚、阅读卡片与课表顶栏窄屏溢出修复 (`LegalGateScreen`、`LegalDocSelector`、`LegalMarkdownReader` & `ScheduleScreen`)**：
  - 为 `LegalGateScreen._buildReaderFooter()` 本地签署存证行内 `Text` 外包 `Expanded`，为 `LegalDocSelector` 分段标签增加横向滚动与 `Flexible(..., overflow: TextOverflow.ellipsis)`，为 `LegalMarkdownReader` 阅读完成状态行 `Text` 外包 `Flexible`，并为 `LegalGateScreen` 在窄屏高缩放场景下提供自适应纵向滚动布局；
  - 为 `ScheduleScreen` 顶栏 `AppBar` 标题 `'金花课表'` 外包 `Flexible(..., overflow: TextOverflow.ellipsis)` 并在窄屏（`!isWide`）模式下收紧右侧按钮间距与密度，消除 320–360dp 屏幕/大字号下的横纵向溢出。

## [2.4.0-pre2] - 2026-11-14

金花助手 `v2.4.0-pre2`（开发预览版 · 损坏缓存重置去重与未捕获异常消零、模型反序列化契约强化与多模块解析隔离、WebView 同步弹窗窄屏溢出/根导航退栈防护、Provider 可注入实例完备化）！

### Fixed
- **BUG-1 损坏重置回调去重与未捕获异步异常消除 (`ScheduleScreen`、`GradesScreen`、`ExamsScreen` & `DecryptionErrorView`)**：
  - 将三处页面的 `DecryptionErrorView.onReset` 回调从冗余调用 `provider.clearAll()` 收口为纯 UI SnackBar 提示（`已重置损坏缓存与主密钥，请重新同步教务数据`），并在回调执行前校验 `context.mounted`，避免在 `resetCorruptedDataWithReport()` 与 `resetInMemoryAfterCorruptReset()` 已完成全盘物理清理后二次删盘及抛出未捕获 `StorageWriteException`。
- **BUG-2 核心业务模型 `fromJson` 必需字段强校验与实时解析隔离 (`Course`、`GradeItem`、`ExamItem` & `SyncResultParser`)**：
  - 为 `Course.fromJson`、`GradeItem.fromJson` 与 `ExamItem.fromJson` 增加严格字段与结构校验（拒绝 `[{}]`、关键字段缺失或空名称等畸形数据并抛出 `FormatException`），确保畸形本地缓存可正确触发 `StorageFormatException` 与 `hasDataFormatError` 门禁；
  - 在 `SyncResultParser` 中抽取 `_parseModelList<T>()` 并在 `parseSyncAllResult()` 内为课表/成绩/考试增加独立异常隔离，单条畸形 DOM 项或单一模块解析异常不会拖垮同批次其他健康模块。
- **BUG-3 WebView 同步弹窗窄屏布局溢出与路由安全退栈 (`WebViewSyncDialogs`)**：
  - 为 `showSimpleNoticeDialog()`、`showSmartRouteHintDialog()`、`showModuleSuccessDialog()` 与 `showMissingTableDialog()` 标题行中的 `Text` 外包 `Expanded`，消除大字号/窄屏场景下的 `RenderFlex` 横向溢出；
  - 将 `showModuleSuccessDialog()` 与 `showSyncAllSummaryDialog()` 中未校验 `context.mounted` 的裸 `Navigator.pop()` 替换为 `if (context.mounted) { unawaited(Navigator.of(context).maybePop()); }`，防止根导航栈误弹窗黑屏。

### Changed
- **Provider 实例级依赖注入完备化 (`StorageService`、`ScheduleProvider`、`GradesProvider` & `ExamsProvider`)**：
  - 为 `StorageService` 增加 `cryptoService` 实例只读属性，并为 `ScheduleProvider`、`GradesProvider` 与 `ExamsProvider` 构造函数新增可选 `{StorageService? storage, AppCryptoService? crypto}` 参数，内部统一经由实例门面委派持久化与密钥操作，兼顾默认全局单例体验与测试隔离。

## [2.4.0-pre1] - 2026-11-14

金花助手 `v2.4.0-pre1`（开发预览版 · 安全 Fail-Closed 全链路加固、JSON 格式损坏显式隔离、Windows 单实例防重开、Android R8 体积混淆裁剪、超长模块解耦与可注入服务体系、`dart analyze --fatal-infos` 全量清零）！

### Fixed
- **P0-1 主密钥异常类型收敛与 Fail-Closed 全链路一致化 (`AppCryptoService`)**：
  - 将 `_loadOrCreateMasterKey()` 中安全存储读取失败、主密钥长度非 64 位或含非法十六进制字符抛出的 `StateError` / `FormatException` 统一收敛为 `CryptoKeyException`；
  - 保证 `loadEncryptedStringWithStatus()` 在旧版明文透明迁移路径下与密文读取路径均严格遵守 Fail-Closed 契约并精确标记 `keyBlockedMigration`。
- **P0-2 缓存 JSON / 模型格式损坏停止静默吞错 (`StorageService`、`ScheduleProvider`、`GradesProvider`、`ExamsProvider` & `DecryptionErrorView`)**：
  - 新增 `StorageFormatException` 与 `StorageService.decodeJsonList()`，移除 `loadCoursesWithStatus()` 对 JSON 反序列化异常返回 `[]` 的静默吞错；
  - 在 `ScheduleProvider`、`GradesProvider` 与 `ExamsProvider` 中区分密钥/AEAD 解密失败（`hasDecryptionError`）与结构损坏失败（`hasDataFormatError`），并暴露统一的 `hasStorageError` 门禁状态；
  - `DecryptionErrorView` 支持 `isFormatError` 分流提示，明确告知“本地数据格式损坏”而非误报“密钥不可用”。
- **P0-3 Windows 桌面端单实例互斥锁与既有窗口前置唤醒 (`windows/runner/main.cpp`)**：
  - 引入命名内核互斥体 `Local\JinhuaAssistant_SingleInstance_Mutex_v1`；当检测到已有实例运行时，通过 `FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"\u91d1\u82b1\u52a9\u624b")` 还原最小化窗口并前置聚焦后安全退出，消除双开导致的 `SharedPreferences` 与 WebView2 数据目录写入竞争。
- **P1-7 死代码清理与 README 同步机制措辞修正**：
  - 移除 `SyncScriptBuilder` 中未使用的 `isNotLoggedIn` 冗余变量；
  - 将 `README.md` 中教务全量同步描述由“并发”修正为符合实际分步管线实现的“顺序/分步全量拉取”与“一键全量同步”。

### Refactored & Improved
- **P1-1 超长 UI/协调模块职责拆分**：
  - 将原 `webview_sync_coordinator.dart` 拆分为核心协调器与独立模块：`WebViewSyncDialogs`（结果与部分异常弹窗呈现）与 `WebViewSyncCalibration`（教学周自动校准与磁盘回滚协同）；
  - 将原 `legal_gate_screen.dart` 拆分为阅读容器组件 `LegalMarkdownReader`、撤回确认与状态弹窗模块 `LegalRevokeDialogs` 及精简后的页面主视图。
- **P1-2 课程解析规则与日期时间格式化共享收敛**：
  - 新增 `CourseScheduleParser` 统一承载教学周字符串解析（`parseWeeks`）、中括号连排节次解析（`parseBracketSections`）、伪课程清洗与智能去重逻辑，`ScheduleProvider` 委托调用不再内联重复正则；
  - 新增 `DateTimeUtils` 统一承载分模块短同步时间 (`MM-dd HH:mm`) 与诊断完整时间戳 (`yyyy-MM-dd HH:mm:ss`)，消除各页面及服务间的 `_formatSyncTime` 重复实现。
- **P1-3 核心服务实例注入化改造（完全向后兼容既有静态 API）**：
  - 为 `AppCryptoService`、`StorageService`、`LegalService`、`DiagnosticsService` 提供可构造、可独立注入依赖的实例及 `*Instance()` 方法，同时保留原有 `.instance` 单例与静态门面方法以确保全量既有调用方平滑兼容。

### CI/CD & Engineering
- **P1-4 Android Release 启用 R8 代码混淆裁剪与资源收缩**：
  - 在 `xaut_app/android/app/build.gradle.kts` 的 `release` 构建类型启用 `isMinifyEnabled = true` 与 `isShrinkResources = true`，并配置针对 `flutter_secure_storage`、`webview_flutter_android`、`share_plus` 及通道反射类的高兼容性 `android/app/proguard-rules.pro`。
- **P1-5 启用更严格的 Dart 静态分析规则 (`analysis_options.yaml`)**：
  - 新增启用 `unawaited_futures`、`discarded_futures`、`cancel_subscriptions` 与 `avoid_catches_without_on_clauses` 四项严格 lint 规则，全量修复既有代码及测试中的 73 项隐患并实现 `dart analyze --fatal-infos` 零告警通过。
- **P1-6 CI 流水线集成覆盖率报表归档与最低门禁**：
  - 在 `.github/workflows/ci_cd.yml` 的 `quality_check` 任务中新增 `Coverage Summary & Threshold Gate`（行覆盖率 < `65.00%` 阻断并向 GitHub Step Summary 输出统计）与 `Upload Coverage Report`（归档 `lcov.info`）。

### Tests
- 在 `app_crypto_service_test.dart`、`storage_lifecycle_smoke_test.dart`、`schedule_layout_test.dart` 与 `diagnostics_service_test.dart` 中新增回归测试，覆盖 `CryptoKeyException` 异常统一、JSON 格式损坏 Fail-Closed 状态隔离与 `DecryptionErrorView` 提示分流、`CourseScheduleParser` / `DateTimeUtils` 边界行为及服务多实例零污染隔离；
- Flutter 单元与组件测试扩充至 **162 项** 全绿通过（行覆盖率 **74.59%**），Node 24 JSDOM 解析器回归测试保持 **30 项** 全通。

## [2.3.9-rc5] - 2026-11-14

金花助手 `v2.3.9-rc5`（候选发布版 · Android 原生清理回调与目录结果校验、学期基准回滚状态精确透传、损坏重置按模块事务隔离与早停保护、`.ics` 课程与考试 UID 碰撞消除）！本候选版本全面修补 `v2.3.9-rc4` 静态审查确认的 4 项问题并完善全路径异常注入与唯一性回归测试。

### Fixed
- **Android 撤回清理异步等待与底层返回值核验 (`MainActivity.kt` & `LegalService`)**：
  - `MainActivity.kt` 改用 `cookieManager.removeAllCookies { _ -> ... }` 回调等待 Cookie 异步清除并 `flush()` 完成后再清理目录，严格检查 `cacheDir`、`codeCacheDir` 与 `app_webview` 每一次 `deleteRecursively()` 的布尔结果并向上返回真实清理状态（遵循 Android SDK 契约，不把“无旧 Cookie 时回调返回 `false`”误判为失败）；
  - `LegalService.revokeAndClearAll()` 严格校验原生 `invokeMethod<bool>('clearWebViewData') == true`，原生返回 `false` 时自动执行 Cookie 兜底并诚实保留 `webviewCleaned = false`。
- **学期基准回滚状态精确感知与防误报 (`ScheduleProvider`、`WebViewSyncCoordinator` & `WeekSelectorSheet`)**：
  - `ScheduleProvider._persistCalibrationState()` 消除重复二次回滚调用，新增只读状态 `lastCalibrationRollbackFailed` 明确标示基准磁盘回滚是否真正完成；
  - `WebViewSyncCoordinator` 分别校验 `coursesRestored` 与 `calibrationRollbackFailed`，仅当课表快照与学期基准磁盘均确认回滚成功时才提示“已回滚保留原课表与原学期基准”；若原课表已恢复但基准磁盘回滚未完成，明确展示部分不一致警示；
  - `SemesterCalibrateDialog` 同步区分普通保存失败与基准磁盘回滚未完成提示。
- **损坏缓存重置按模块事务保护与首个失败早停 (`StorageService` & `DecryptionErrorView`)**：
  - `StorageService.resetCorruptedDataWithReport()` 改为按课表 / 成绩 / 考试三模块顺序依次调用 `deleteKeysSafely()`：先删模块附属键，失败立即回滚并**中止后续模块删除**（绝不波及后续健康模块），返回 `clearedModules` 与 `failedModule`；仅全部模块均成功后再销毁主密钥；
  - `DecryptionErrorView` 按实际 `clearedModules` 重置内存并准确提示首个失败模块名。
- **`.ics` 课程与考试事件 UID 唯一性与零碰撞加固 (`CalendarExportService`)**：
  - 课程 UID 纳入 `endSection`（跨度 `stepCount`）、`room`、`teacher` 确定性摘要；考试 UID 纳入 `courseCode`、`examTime`、`campus`、`room`、`batch` 确定性摘要（严格不含座位号）；
  - 单次导出内引入 `seenUids` 确定性去重，保证同一逻辑事件跨次导出恒定、同一 `.ics` 文件内 100% 唯一。

### Tests
- **补齐 `v2.3.9-rc5` 4 项修复回归测试**：
  - `legal_service_test.dart`：Android 原生通道返回 `false` 时校验不误报 `webviewCleaned = true` 并走兜底；原生通道成功等待回调后才返回清理完成；
  - `app_crypto_service_test.dart`：损坏重置中间模块附属键/主键失败时，验证**不继续删除后续模块**、回滚当模块已删附属键、保留主密钥并准确报告 `clearedModules` / `failedModule`；
  - `storage_lifecycle_smoke_test.dart`：`syncSchedule`（与 `SemesterCalibrateDialog`）遇到“新课表回滚成功但旧学期基准磁盘回滚失败”场景时，明确告警基准回滚未完成而非误报完整恢复；
  - `calendar_export_service_test.dart`：新增同名同起点不同节次跨度/不同教室课程、`exam` 同名同时间不同校区/考场/批次，以及整文件展开 UID 100% 唯一性与稳定性断言。

## [2.3.9-rc4] - 2026-11-14

金花助手 `v2.3.9-rc4`（候选发布版 · 多键清空原子反转保护、学期校准与课表提交全链路回滚、`WeekSelectorSheet` 保存结果诚实校验、`AppCryptoService` 迁移补偿闭环、损坏数据安全销毁序反转与强智解析短行越界防护）！本候选版本全面修复 `v2.3.9-rc3` 静态与运行时交叉评审发现的 6 项问题并补齐回归测试。

### Fixed
- **多键清空顺序反转与事务回滚保护 (`StorageService` & 三端 `Providers`)**：
  - 新增 `StorageService.deleteKeysSafely()`：先快照并删除同步时间/汇总/基准等附属键，任一步失败即立即回滚已删附属键并返回失败，确认全部附属键删除成功后再最后删除核心数据主密文键（`xaut_cached_courses` / `xaut_cached_grades_v1` / `xaut_cached_exams_v1`），彻底消除“主数据已被删而系统却抛异常宣称已保留原数据”的数据丢失隐患。
- **学期基准与课表同步双阶段全链路回滚 (`ScheduleProvider` & `WebViewSyncCoordinator`)**：
  - `ScheduleProvider` 新增 `removeSemesterStartDate()` / `removeSemesterName()` 与 `restoreCoursesSnapshot()`：当初始无学期基准（`prevStart == null`）或无学期名称且回写持久化失败/抛异常时，精准删除本轮新落盘键，确保重启后状态严格还原；
  - `WebViewSyncCoordinator` 新增 `_persistCoursesAndCalibrationAtomic()`：当 `updateCourses` 成功但随后 `_commitPendingWeekCalibration` 保存失败时，自动回滚恢复原课表与同步时间快照并诚实向用户提示回滚结果或部分不一致警告。
- **手动选择开学日弹窗诚实反馈 (`WeekSelectorSheet`)**：
  - `WeekSelectorSheet` 在提交 `calibrateFromStartDate` 前严格捕获异常并校验 `bool` 返回值；仅当持久化确认成功后才关闭弹窗并提示成功，保存失败时保持弹窗开启并弹出红色错误提示条。
- **本地密文升级失败观测与重试闭环 (`AppCryptoService`、`StorageService`、`DiagnosticsService` & `DiagnosticsDialog`)**：
  - `_upgradeToV2()` 在 `CryptoKeyException` 时同步登记 `key_unavailable`，`retryPendingMigrationsWithReport()` 按单键隔离异常处理避免首个密钥失败阻塞后续可升级键；
  - 课表/成绩/考试 `Provider` 加载与写入链路透传 `hasMigrationFailure` 并自动补偿重试，`DiagnosticsSnapshot` 与 `DiagnosticsDialog` 新增 `密文升级状态` 展示与一键 `重试密文升级` 入口。
- **损坏缓存销毁顺序与 UI 恢复门禁 (`StorageService` & `DecryptionErrorView`)**：
  - 新增 `StorageService.resetCorruptedDataWithReport()`：先清空全部 9 个本地缓存与元数据键，确认全部删除成功后再调用 `AppCryptoService.destroyMasterKey()`，任一本地键删除失败即中止并保留主密钥，避免误伤未损坏模块；
  - `DecryptionErrorView` 严格检查销毁结果：失败时弹出错误提示并停留在异常修复视图，成功后同步执行三端 `resetInMemoryAfterCorruptReset()` 并回调 `onReset()`。
- **强智成绩与考试解析短行边界防护 (`qiangzhi_parser.js`)**：
  - `parseQiangZhiGrades` 与 `parseQiangZhiExams` 统一通过索引边界检查 helper（`readCellText` / `readExamCell`）安全读取单元格文本，当表格行单元格总数 `>= 3` 但少于表头列数（如 `colspan` 提示行或残缺行）时安全返回空串，避免 `TypeError: Cannot read properties of undefined (reading 'trim')`。

### Tests
- **补齐 `v2.3.9-rc4` 6 项修复全维度回归测试**：
  - `parser_test/parser.test.js`：成绩表含 `>= 3` 单元格的短行/合并单元格提示行不崩溃且不漏提后续有效成绩；考试表短行边界容错；
  - `app_crypto_service_test.dart`：`retryPendingMigrationsWithReport` 单键密钥异常隔离与后续可升级键成功恢复、主密钥阻塞标志校验；`resetCorruptedDataWithReport` 先删 9 键再销毁主密钥顺序验证及失败保留主密钥；
  - `diagnostics_service_test.dart`：`DiagnosticsSnapshot` 暴露待迁移计数/密钥阻塞标记，及 `DiagnosticsDialog`「重试密文升级」按钮交互验证；
  - `storage_lifecycle_smoke_test.dart`：三端 `clearAll()` 附属键/主键失败均完整保留磁盘与重启恢复数据；`ScheduleProvider` 初次无基准/有基准校准失败及异常后重启磁盘一致；`WebViewSyncCoordinator` 基准保存失败自动回滚新课表（及回滚再失败警告）；`WeekSelectorSheet` 返回 `false` 与抛异常时不关窗不误报；`DecryptionErrorView` 清空失败时停留在错误页、成功时重置内存态并回调退出；三端 `Provider` 迁移失败标记与下一次保存自动补偿清理验证。

## [2.3.9-rc3] - 2026-11-13

金花助手 `v2.3.9-rc3`（候选发布版 · 密钥/加密迁移 Fail-Closed 收口、双端授权撤回清理诚实汇报、学期基准原子提交、清空确认防假成功、成绩统计/跨夜考试与 Windows 桥接细节修复）！本候选版本逐项落地 `v2.3.9-rc2` 全量深度缺陷排查清单，并补齐完整单元与生命周期回归测试。

### Fixed
- **密钥升级与加密迁移 Fail-Closed 闭环 (`AppCryptoService`)**：
  - 将旧明文与 `ENC:v1:` 升级至 `ENC:v2:` 的持久化逻辑收敛为统一 helper（`_upgradeToV2()`），严格检查 `saveEncryptedString` 返回值并透传密钥故障（`CryptoKeyException`），严禁将密钥异常误判为“旧数据可继续降级返回”；
  - 新增 `loadEncryptedStringWithStatus()`、失败键追踪集合 `pendingMigrationKeys` / `hasPendingMigrationFailure` 与补偿方法 `retryPendingMigrations()`，确保升级写入失败时保留显式状态并支持就地重试。
- **双端隐私撤回与补偿清理诚实报告 (`LegalService.revokeAndClearAll`)**：
  - **Android**：当原生 WebView 清理失败或不可用时不再因 Cookie 兜底成功而误置 `webviewCleaned = true`；新增 `webviewCookiesClearedOnly` 状态标识，并在 `describeItems()` 中明确告知用户仅清理 Cookie、WebView 缓存未确认清理；
  - **Windows**：将 `realDir.exists()` / `oldDir.exists()` 纳入权限异常捕获并保护 `_wipeWindowsDirectories()` 外层调用，确保目录被占用或抛出异常时可靠落盘 `pending_windows_wipe` 延迟清理标记。
- **课表同步与学期周次校准原子提交 (`ScheduleProvider` & `WebViewSyncCoordinator`)**：
  - 将学期校准拆分为「只读评估与用户确认（`_prepareWeekCalibration`）」与「课表落盘成功后再提交基准（`_commitPendingWeekCalibration`）」两阶段，彻底杜绝“确认更换学期基准但课表写入失败，导致新基准与旧课表混用”的状态撕裂；
  - 同步收口 `ScheduleProvider` 校准方法（`calibrateFromCurrentWeek`、`calibrateFromStartDate`、`setSemesterNameOnly`），先持久化并通过返回值校验后再更新内存态。
- **本地清空操作原子校验与错误反馈 (`StorageService`、三端 `Providers` & 主页 UI)**：
  - `StorageService.clearCourses()`、`resetCorruptedData()` 与 `removeKey()` 全面核验底层删除返回值；三端 `Provider.clearAll()` 在确认磁盘清除成功后再重置内存态，失败时抛出 `StorageWriteException`；
  - 课表、成绩、考试主页面清空确认弹窗补充异常捕获，磁盘删除失败时保留原有数据并弹出红色错误提示条，不再误报“已清空”。
- **成绩 GPA 缺失兜底与去重门数统计 (`qiangzhi_parser.js`、`GradeItem` & `GradeCalculator`)**：
  - `qiangzhi_parser.js` 与 `GradeItem.fromJson` 将缺失或非数值 GPA 单元格区分标记为 `-1`（明确保留教务原文 `"0"` 分绩点为 `0`），使缺失 GPA 的课程能在去重比较与 GPA 计算中统一按成绩映射表回退换算；
  - 修复 `GradeCalculator` 中 `totalCourses` 统计口径，按课程标识（`_courseKey`）去重统计总门数（含未通过或缓考独立课程），避免同一门课补考/缓考导致门数重复累加。
- **跨夜考试结束时间与 Windows 同 URL 重载竞态 (`Exam` & `WebViewPlatformAdapter`)**：
  - `Exam.tryParseTime()` 当解析出的结束时间早于开始时间时顺延至次日（`Duration(days: 1)`），正确支持跨零点考试倒计时、进行中状态与 `.ics` 日历导出；
  - `WebViewPlatformAdapter.handleWindowsLoadingStateChange()` 在初始化后任意 `false -> true` 加载开始边沿均取消未完成的 JS 桥接回调，修复 Windows 同 URL 刷新/重载残留旧请求超时或串包的问题。

### Tests
- **全面覆盖 9 项回归与故障注入测试**：
  - `app_crypto_service_test.dart`：旧明文/`ENC:v1:` 升级遇 `CryptoKeyException` Fail-Closed 与写盘失败 `retryPendingMigrations` 恢复；
  - `legal_service_test.dart`：Android 原生失败仅清 Cookie 的状态拆分，以及 Windows 目录删除抛异常时可靠写入 `pending_windows_wipe`；
  - `parser.test.js` & `grade_calculator_test.dart`：缺失 GPA (`-1`) 与显式 `"0"` 区分、统一换算以及同课程重复/缓考/挂科 `totalCourses` 统计口径；
  - `calendar_export_service_test.dart`、`exams_provider_test.dart` & `webview_sync_and_bridge_test.dart`：跨夜考试 `DTEND` / 进行中状态与 Windows `handleWindowsLoadingStateChange(true)` 同 URL 重载取消；
  - `storage_lifecycle_smoke_test.dart`：新增全量同步课表保存失败保留原学期基准，以及三端 `clearAll()` 磁盘删除失败保留数据与 UI 错误提示烟雾测试。

## [2.3.9-rc2] - 2026-11-13

金花助手 `v2.3.9-rc2`（候选发布版 · 局部同步失败建模、时间戳重试恢复与全量空数据单轮写入去重）！本候选版本响应 `v2.3.9-rc1` 专项审查反馈，进一步消除部分成功状态下的文案歧义与全量空数据分支重复落盘风险。

### Fixed
- **部分成功状态显式建模与同步时间重试 (`StorageWriteException`、`Providers` & `WebViewSyncCoordinator`)**：
  - 在 `StorageWriteException` 中新增 `dataSaved` 与 `pendingSyncTime` 字段，严格区分“主数据写盘失败（全保留）”与“主数据已保存并更新界面、仅同步时间写入失败（部分成功）”；
  - 三端 Provider（`ScheduleProvider`、`GradesProvider`、`ExamsProvider`）新增 `retrySaveSyncTime()` 方法，支持仅补写失败的同步时间戳而无需重新抓取教务；
  - `WebViewSyncCoordinator` 单模块弹窗与 `syncAll()` 摘要行如实区分局部成功提示文案（不再误称“未覆盖界面展示”或“已保留原数据”），并在界面直接提供「重试写入时间」操作。
- **消除全量空数据分支重复清空 (`WebViewSyncCoordinator.syncAll`)**：
  - 将原先全量空数据路径的两轮独立写入合并为单轮逐模块持久化；持久化完成后仅在全部 `empty` 且全无错时弹出简洁空数据对话框，彻底避免部分失败场景下二次清空覆盖首次错误信息。

### Tests
- **补强局部成功 UI、重试恢复与单轮清空断言 (`storage_lifecycle_smoke_test.dart`)**：
  - 完善场景 5b 断言：同步时间返回 `false` 时验证新数据与 UI 已刷新、同步时间保留旧值，并验证 `retrySaveSyncTime()` 可恢复更新；
  - 新增场景 6（单模块同步部分成功弹窗文案精确性与点击「重试写入时间」恢复）与场景 7（全量空数据即使出现局部失败也严格只写盘一轮、不重复清空并支持就地重试）。

## [2.3.9-rc1] - 2026-11-13

金花助手 `v2.3.9-rc1`（候选发布版 · 本地持久化事务隔离与撤回诚实反馈加固）！本候选版本聚焦底层存储生命周期一致性、权限撤回补偿准确性与跨层集成冒烟覆盖，为后续 `v2.4.0` 新功能演进打牢可靠性基线。

### Fixed
- **单模块清空边界隔离 (`StorageService.clearCourses`)**：
  - 修复执行「清空课表数据」时连带删除 `keyLastGradesSync` 与 `keyLastExamsSync` 导致成绩/考试同步时间丢失的问题；现在仅清理课表及课表学期上下文，全量清理保持仅在 `resetCorruptedData()` 与 `revokeAndClearAll()` 中触发。
- **撤回清理结果与冷启动补偿提示严格对齐 (`LegalService` & `LegalGateScreen`)**：
  - 在 `RevokeCleanupResult` 中按主密钥、Preferences、WebView 与 Windows 目录拆分反馈真实状态，并准确记录 `masterKeyPendingQueued` 与 `windowsPendingQueued`；
  - 仅对真正写入冷启动补偿队列的项目承诺“下次启动自动补偿擦除”；对 Android WebView 清理失败、`prefs.clear()` 失败或补偿标记写盘失败等未入队项，弹窗按项如实披露结果并提供「重试清理」与系统手动清理指引。
- **三端 Provider 持久化原子边界 (`ScheduleProvider`、`GradesProvider`、`ExamsProvider` & `WebViewSyncCoordinator`)**：
  - 统一升级为“先加密写入磁盘并校验返回值 `== true`（以及同步时间写入成功），再原子提交内存状态与刷新 `notifyListeners()`”；
  - 磁盘返回 `false` 或安全存储抛出异常时完整保留原内存数据、原筛选条件与原同步时间并向上抛出 `StorageWriteException` / 底层异常，在 `WebViewSyncCoordinator` 中按模块隔离捕获并向用户如实反馈。

### Tests
- **补齐 P1 关键跨层集成冒烟测试 (`storage_lifecycle_smoke_test.dart` & 回归用例)**：
  - 新增并覆盖 5 项全链路生命周期冒烟测试：旧版明文与 `ENC:v1:` 升级至 `ENC:v2:` 后模拟重启恢复、安全存储故障保留旧数据、UI 清空课表后重启不影响成绩/考试同步时间、撤回失败诚实弹窗/补偿队列一致性，以及写入返回 `false` 或部分写入失败时不同步更新界面与同步时间；
  - 补充 `legal_service_test.dart` 对 Android WebView 失败与 `prefs.clear() == false` 边界的断言，并修正 `diagnostics_service_test.dart` 单模块清空期望。

## [2.3.8] - 2026-11-13

金花助手 `v2.3.8`（脱敏诊断弹窗结构化 UI 重构补丁版）发布！本版本彻底改善客户端内查看诊断摘要的阅读体验，将原先弹窗内直接展示的原始 Markdown 源码重构为分段式 Material 3 原生结构化卡片与状态徽章，同时在「复制到剪贴板」时继续保留完整脱敏 Markdown 报告以便一键粘贴提交 GitHub Issue。

### UX Improvements
- **诊断弹窗原生结构化界面 (`DiagnosticsDialog` & `DiagnosticsService`)**：
  - 在 `DiagnosticsService` 新增 `DiagnosticSnapshot` 结构化快照模型与 `collectSnapshot()`，统一服务于界面渲染与 Markdown 报告生成；
  - 重构 `DiagnosticsDialog` 为分组 Material 3 原生卡片，直观呈现「运行环境」「模块本地同步时间」与「最近一次教务同步遥测」；
  - 为课表、成绩、考试同步状态新增语义化徽章（`正常 (ok)` / `无数据 (empty)` / `未登录` / `异常 (error)` / `未触发`）与脱敏异常类别标签；
  - 点击「复制到剪贴板」仍导出完整脱敏 Markdown 报告，保持与 `.github/ISSUE_TEMPLATE/bug_report.yml` 模板无缝对接。

### Infrastructure & Tests
- **CI 依赖维护与测试加固**：
  - 在 `.github/dependabot.yml` 新增 `github-actions` 生态每周自动检查；
  - 增强 `widget_test.dart` 诊断弹窗测试，覆盖结构化卡片、状态徽章及非原始 Markdown 直出断言，确保无敏感信息泄露。

## [2.3.7] - 2026-11-13

金花助手 `v2.3.7`（脱敏诊断摘要入口前移优化补丁版）发布！本版本优化了客户端脱敏诊断摘要的触发层级，将原本隐藏在「关于与法律条款」第 4 个标签页（「开源致谢」）最底部的诊断按钮大幅前移，用户现在可直接从主页面右上角「...」菜单一键查看诊断摘要，或在进入「关于与法律条款」时无需切换标签或滚动即可在底部直接操作。

### UX Improvements
- **一级菜单直达脱敏诊断摘要 (`DiagnosticsDialog`)**：
  - 将诊断摘要弹窗抽离为共享组件 `DiagnosticsDialog`；
  - 在课表、成绩、考试三大主页面的右上角「更多操作 (`...`)」菜单中新增「查看诊断摘要」入口，点击即可直接弹出并复制脱敏诊断报告。
- **关于页底部常驻诊断与反馈入口 (`LegalGateScreen`)**：
  - 将「查看并复制诊断摘要」与「复制开源仓库 / 问题反馈地址」按钮从「开源致谢」正文底部移至「关于与法律条款」常驻底栏，无需切换 Tab 或长距离滚动即可操作；
  - 同步更新 `.github/ISSUE_TEMPLATE/bug_report.yml` 缺陷申报指引文案。

### Tests
- **组件交互测试增强 (`widget_test.dart`)**：
  - 更新 `LegalGateScreen` 关于页测试，验证不切换「开源致谢」Tab 且不滚动即可在底部直接点击诊断摘要按钮；
  - 新增 `ScheduleScreen` 右上角更多菜单直接打开诊断摘要弹窗的组件测试，Flutter 全量测试增至 **121 项**。

## [2.3.6] - 2026-11-13

金花助手 `v2.3.6`（本地存储密码学 AAD 键名强绑定与安全加固正式版）发布！本版本将端侧 AES-256-GCM 密文信封升级至 `ENC:v2:`，把 `SharedPreferences` 存储键名作为 AEAD AAD（Additional Authenticated Data）参与完整性认证，彻底杜绝跨键密文替换风险，同时保持对存量 `ENC:v1:` 密文与旧版明文 JSON 的平滑自动升级兼容。

### Security
- **密文信封升级 `ENC:v2:` 与 AAD 键名强绑定 (`AppCryptoService`)**：
  - `encrypt()` / `decrypt()` 支持可选 `associatedData`（AEAD AAD）参数，密文信封版本号升级为 `ENC:v2:`；
  - `saveEncryptedString()` / `loadEncryptedString()` 自动将存储键名（`xaut.sp.v2:<key>`）绑定进 AES-256-GCM 认证标签计算，跨键迁移或替换密文时直接触发 AEAD 认证失败并抛出 `CryptoException`；
  - **向下兼容与自动升级**：保留对历史 `ENC:v1:` 密文（无 AAD）及旧版明文 JSON 的读取兼容，并在读取时自动平滑升级重存为绑定当前键名的 `ENC:v2:` 密文；
  - **严格拒绝未知密文版本**：遇到未知 `ENC:` 版本前缀（非 `ENC:v1:` / `ENC:v2:`）时显式抛出异常，坚决杜绝降级按明文透出。

### Tests
- **密码学与兼容性回归测试 (`app_crypto_service_test.dart`)**：
  - 新增 5 项单元测试，覆盖 AAD 匹配/失配/缺失校验、空明文+AAD 加解密、SharedPreferences 跨键密文替换拦截、`ENC:v1:` 兼容解密与自动升级 `ENC:v2:`，以及未知 `ENC:` 前缀拒绝；
  - Flutter 单元与组件测试用例总数扩充至 **120 项** 全绿通过。

## [2.3.5] - 2026-11-12

金花助手 `v2.3.5`（西理工官方学业成绩与 GPA 算法对齐正式版）发布！本版本与西安理工大学教务处官方盖章《学生学业成绩表》进行全真逐项公式对账，彻底解决同门课程正考与补考/重修去重、补考及格官方 0 绩点保持、五级制 90/80/70/60 标准分换算以及官方加权均分分子规则，实现 App 端动态加权平均分、平均 GPA、总学分及课程门数与教务处官方成绩单 100% 精确一致。

### Calculation Alignment (Official XAUT Rules)
- **同门课程初修与补考/重修去重 (`GradeCalculator.calculateSummary`)**：
  - 以课程代码（或课程名）为键进行去重聚合，当一门课存在多次考试记录（如正考不及格 + 补考及格）时，优先保留绩点高者；绩点相同时保留数值成绩/折算分更高者；
  - 杜绝多条考试记录导致学分被重复累加、拉大分母并拉低平均 GPA 的问题；
  - 课程总数准确反映去重后的有效门数，与官方成绩单完全对齐。
- **信赖官方绩点与补考 0 绩点保持**：
  - 直接信赖教务系统针对课程行给出的非负绩点，坚决消除补考及格（60 分）官方 0.0 绩点被误用兜底公式算出额外绩点的缺陷；
  - 百分制兜底公式同步校准为西理工官方基准 `(分数 - 45) / 10`。
- **五级制折算标准分官方公式映射 (`fiveLevelGradeMap`)**：
  - 严格对齐官方换算公式 `标准分 = 绩点 * 10 + 45`：
    - 优/优秀：90 分（4.5 绩点）；
    - 良/良好：80 分（3.5 绩点）；
    - 中/中等：70 分（2.5 绩点）；
    - 及格：60 分（1.5 绩点）；
    - 不及格：0 分（0.0 绩点）。
- **官方加权平均成绩分子规则**：
  - 严格对齐官方成绩单算式：若课程有效绩点 `effGpa > 0`，其得分参与加权平均成绩分子累加；
  - 若课程有效绩点 `effGpa == 0`（如补考及格 60 分或不及格课程），其学分正常计入加权分母，但分子得分为 `0.0`。

### Tests
- **全真官方规则测试覆盖 (`grade_calculator_test.dart`)**：
  - 新增匿名合成数据集全真对账用例（覆盖两学期 28 条原始考试记录、同门正考不及格与补考及格、五级制及全学期汇总），100% 吻合官方单学期与全学期 GPA、加权均分、总学分与门数；
  - 同步更新现有测试对五级制 90 分标准分映射的断言；
  - Flutter 单元与组件测试用例总数扩充至 **115 项** 全绿通过。

## [2.3.4] - 2026-11-12

金花助手 `v2.3.4`（稳定性、数据安全与可观测性正式版）发布！本版本全面修复安全存储故障路径（引入 Fail-Closed 主密钥安全门禁与同步时间戳先加密后落盘机制）、重构授权撤回与冷启动残留补偿机制、增加成绩与考试分模块独立同步时间戳与界面显示、引入 100% 纯端侧脱敏诊断摘要服务及 GitHub 缺陷申报模板，并完成 CI/CD 编译缓存与网络容错加固。

### Security & Data Safety (Fail-Closed)
- **安全存储故障阻断落盘 (Fail-Closed Master Key)**：
  - 重构 `AppCryptoService._loadOrCreateMasterKey()`，消除生产环境下 `MissingPluginException` 被静默降级为临时内存密钥的安全缺陷；
  - 生产环境下当安全存储通道不可用时，严格抛出 `CryptoKeyException` 阻断落盘，防止生成重启后永久无法解密的新数据；
  - 仅在显式单元测试标记（`AppCryptoService.allowInMemoryTestKey = true`）下允许内存测试密钥。
- **课表同步落盘时序原子化 (`StorageService.saveCourses`)**：
  - 调整写入顺序：严格在 `AppCryptoService.saveEncryptedString` 加密写入成功后才更新 `xaut_last_sync` 时间戳，杜绝落盘失败导致时间戳虚假刷新的状态不一致问题。
- **结构化撤回清理结果与冷启动残留补偿 (`RevokeCleanupResult`)**：
  - 重构 `AppCryptoService.destroyMasterKey()` 返回物理删除真实布尔结果；
  - `LegalService.revokeAndClearAll()` 升级为返回结构化 `RevokeCleanupResult`，明确反馈 Preferences 清理、主密钥销毁、WebView 数据与 Windows 目录清理的各分项状态；
  - 针对 Windows 文件占用或安全存储异常导致的未删净项，设置 `pendingMasterKeyWipeKey` 与 `pendingWindowsWipeKey` 标志，在下一次冷启动最早期由 `runPendingWipeIfNeeded()` 执行补偿擦除；
  - `LegalGateScreen` 根据清理结果向用户提供准确的反馈提示（完整清理 vs 待冷启动补偿清理）。

### Observability & UI
- **成绩与考试分模块独立同步时间戳**：
  - `StorageService` 新增 `xaut_last_grades_sync` 与 `xaut_last_exams_sync` 持久化读写，并在清空数据或重置时安全擦除；
  - `GradesProvider` 与 `ExamsProvider` 分别维护 `lastSyncTime`，仅在同步成功或权威空数据写入密文后刷新时间戳，失败与未登录严格保留原时间戳；
  - `GradesScreen` 与 `ExamsScreen` 顶栏实时展示分模块上次同步时间（如 `同步于 11-12 10:30`），方便用户掌握教务数据新鲜度。
- **100% 纯本地脱敏诊断摘要服务 (`DiagnosticsService`)**：
  - 新增 `DiagnosticsService`，内存暂存最近一次教务同步的脱敏遥测数据（触发模式、耗时、各模块状态码与异常类别，绝不记录原始 stack trace 或 HTML 内容）；
  - 提供 `buildDiagnosticReport()` 输出格式化 Markdown 摘要（包含 App 版本、条款版本、平台、WebView2 状态、各模块同步时间戳与最近遥测）；
  - 严格隐私保障：经过 100% 纯本地规则过滤，绝对不含任何学号、密码、Cookie、课程名、成绩、GPA、考试名或原始教务 HTML；
  - 在「关于与法律条款」页面开源致谢卡片底部新增「查看并复制诊断摘要」与「复制开源仓库 / 问题反馈地址」便捷入口，配合确认弹窗与剪贴板一键复制。

### CI/CD & Engineering
- **GitHub Issue 模板与反馈闭环**：
  - 新增 `.github/ISSUE_TEMPLATE/bug_report.yml`，引导用户提供运行平台、版本号、复现步骤及脱敏诊断摘要。
- **README 常见问题与排查指南 (FAQ)**：
  - 新增 FAQ 章节，覆盖校园网 / WebVPN 访问说明、Windows WebView2 与 VC++ 运行库说明、`.ics` 系统日历导入指南及问题反馈途径。
- **CI Android 编译容错与 Gradle 缓存加固**：
  - 在 `.github/workflows/ci_cd.yml` 的 `build_android` 任务中启用 `actions/setup-java@v5` 的 `cache: 'gradle'`；
  - 为 `flutter build apk` 配置 3 次弹性重试机制与 120 秒网络超时（`GRADLE_OPTS`），彻底消除 GitHub 下载 Kotlin 编译器等外部依赖时的偶发 504 Gateway Timeout 导致的流水线误报。

### Tests
- **新增 14 项安全与诊断测试用例**：
  - 新增 `xaut_app/test/diagnostics_service_test.dart`（6 项用例），验证脱敏诊断摘要生成、标准异常类型识别、隐私零泄漏及分模块同步时间戳持久化；
  - `app_crypto_service_test.dart` 扩充 4 项生产 Fail-Closed 单元测试（插件通道缺失拦截、落盘阻断、回读篡改与主密钥删除）；
  - `legal_service_test.dart` 扩充 3 项 `RevokeCleanupResult` 分项清理与冷启动补偿擦除测试；
  - `widget_test.dart` 扩充 1 项诊断摘要弹窗交互组件测试；
  - Flutter 单元与组件测试用例总数扩充至 **114 项** 全绿通过；
  - Node 24 JSDOM 解析器回归测试持续保持 **27 项** 全绿。

## [2.3.3] - 2026-11-09

金花助手 `v2.3.3` 正式版发布！本版本重点进行解析层与状态协调层的模块化重构解耦：收敛 GPA 与学分加权至统一的 Dart 计算器、纯化 JS 为无副作用 DOM 提取器（彻底杜绝双端规则漂移）、清理未使用的死字段、统一跨模块 Bridge 与 CAS 认证工具；同时在工程层面引入 GitHub Dependabot 自动化 pub / npm 依赖安全巡检机制。

### Refactored & Improved
- **GPA 与学分演算权责单一化 (`GradeCalculator`)**：
  - 新建 `GradeCalculator`，统筹西安理工大学百分制、五级制（优/良/中/及格/不及格）与二级制（合格/通过）折算规则；
  - 纯化 `qiangzhi_parser.js` 中 `parseQiangZhiGrades`：JS 仅负责 DOM 原始字段抽取，不再在 WebView 渲染线程中执行重复的浮点加权运算；
  - 彻底消除 JS 端与 Dart 端关于 GPA 折算算法的双重维护与潜在规则漂移隐患。
- **解析层模块化解耦与 Facade 门面化 (`ParserService`)**：
  - 将庞大的 `ParserService`（原 1422 行）解耦为职责单一的独立子模块：
    - `parser/sync_script_builder.dart`：专注跨端 Bridge 注入脚本与异步管线拼接；
    - `parser/sync_result_parser.dart`：专注 JSON 反序列化与实体模型组装；
    - `parser/sync_models.dart`：收敛四态同步状态机与跨模块结果定义；
    - `parser_service.dart`：精简为不足 120 行的高内聚 Facade 门面，完全向后兼容原有静态 API。
- **清除代码冗余与死字段清理**：
  - 彻底移除 `SyncAllResult.gradesSummary` 死字段与相关无用装配逻辑；
  - 提取单一的 `checkAuthJs` 统一认证守卫常量，消除原先在多个注入脚本中重复手写的 4 份 `checkAuth` 函数。

### CI/CD & Engineering
- **引入 GitHub Dependabot 依赖自动化检测**：
  - 新增 `.github/dependabot.yml`，对主工程 `/xaut_app` 的 pub 依赖实施每周（weekly）自动化健康扫描；
  - 对 `/parser_test` 的 npm 测试依赖实施每月（monthly）版本巡检；
  - 针对 Windows C++ 原生插件（`webview_windows`）与 Android Keystore 根密钥托管插件（`flutter_secure_storage`）配置严格的 semver-major 升级保护；
  - 自动复用既有的 GitHub Actions PR 双端编译门禁（`Lint & Tests` + `Build Android` + `Build Windows`），实现依赖升级自动提 PR、全链路编译与单测拦截验证。

### Tests
- **新增纯 Dart GPA 演算单元测试套件**：
  - 新增 `xaut_app/test/grade_calculator_test.dart`（2 项纯 Dart 单元测试），全量覆盖混合制五级/二级折算、缓考/缺考/免考过滤与 0 学分安全处理；
  - Flutter 单元与组件测试用例总数扩充至 **100 项** 全绿通过；
  - 同步更新 Node.js 解析器回归测试，保持 **27 项** 持续全通。
## [2.3.2] - 2026-11-08

金花助手 `v2.3.2` 正式版发布！本版本重点重构考试日程同步状态机，精确区分「空表壳、权威空列表与网络异常」，杜绝弱网与异常网络下误清空本地考试缓存；同时完善 Windows 桌面端运行环境（CMake 随包自动分发 MSVC 运行时 DLL、WebView2 运行时预检与缺失诊断引导卡片），统一合规声明措辞并扩充全套状态机回归测试。

### Fixed
- **考试同步状态机状态精确区分与防误清加固 (`ParserService`)**：
  - 重构 `fetchExamScheduleAsync`，显式拆分并严格维护 `hadTransportError`（网络传输失败）、`confirmedEmptyExamList`（权威空列表确认）与 `isNotLoggedIn`（未登录）三元独立状态；
  - 引入 `isAuthoritativeExamListDoc` 辅助断言，仅当查询列表响应中包含带有合法考试表头（`课程名称`/`考试课程`/`考试时间`）或明确含 `"未查询到数据"` 的表格且全量请求零传输失败时，才返回权威 `empty` 状态允许清空本地旧缓存；
  - 阻断当前页 DOM 与查询外壳页 `/jsxsd/xsks/xsksap_query` 的无数据 `#dataList` 空表壳误触 `confirmedEmptyExamList`；
  - 修复 `buildExamsInjectionScript` 中因当前页存在空表壳将网络 `error` 强转为 `empty` 的逻辑缺陷，单模块同步直接信赖状态机判定，杜绝弱网误清旧缓存；
  - 候选学期遍历时即使发生前序网络重试错误，只要后续候选成功解析到考试记录即按 `ok` 成功返回。

### Added & Improved
- **Windows 桌面端运行环境自主完备与可视化诊断引导**：
  - 更新 Windows `CMakeLists.txt`，构建时自动扫描并随包分发 MSVC C++ 运行时 DLL（`msvcp140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll`），彻底杜绝新装纯净系统因缺失 VC++ Redistributable 导致启动闪退；
  - 在 `WebViewPlatformAdapter` 与 `WebViewLoginScreen` 中新增 Windows Edge WebView2 运行时安装状态检测；当检测到系统未安装 WebView2 时，呈现可视化嵌入式诊断卡片与一键直达微软官方下载引导，告别白屏静默卡死；
  - 完善 `README.md` 与发布说明中关于 Windows 桌面端运行环境（WebView2 与 x64 架构）的系统需求声明。

### Compliance & Documentation
- **统一系统级密钥存储与安全合规表述**：
  - 更新 `THIRD_PARTY_NOTICES.md` 中 `flutter_secure_storage` 说明为「系统安全根密钥托管 (Android Keystore 硬件级 / Windows DPAPI 用户凭据隔离)」，与应用内置开源致谢条款保持严格一致；
  - 更新 `README.md` 中数据安全表述为「大幅降低离线明文泄露风险与非法窥视」，与隐私政策权威表述严格对齐。

### Tests
- **补齐考试状态机与缓存保护回归测试套件**：
  - Node.js JSDOM 解析器测试扩充至 **27 项**（新增测试组 6：覆盖查询外壳空表壳网络失败、当前页空表壳网络失败、权威空列表、多候选跨学期重试成功、混合网络失败防误清、全量成功权威空表 6 大边界场景）；
  - Flutter 单元与组件测试套件扩充至 **98 项**，全量覆盖 `buildExamsInjectionScript` 强转消除断言、`buildSyncAllInjectionScript` 权威空列表状态机断言，以及 `WebViewSyncCoordinator.syncExams` 在 error、timeout、failure 下保留旧考试与 empty 下清空旧考试的断言。

## [2.3.1] - 2026-11-08

金花助手 `v2.3.1` 正式版补丁发布！本版本重点修复在登录教务系统首页一键拉取全部时考试日程获取失败的缺陷，全面提炼共享异步考试拉取管线，增强 DOM 解析容错与表头自适应定位，并扩充回归测试套件。

### Fixed
- **修复教务首页一键拉取全部时考试日程拉取短路缺陷**：
  - 修复登录教务系统首页后「一键拉取全部」因无参直接请求 `/jsxsd/xsks/xsksap_list` 返回空 `#dataList` 表格而短路跳过 `/jsxsd/xsks/xsksap_query` 学期提取与 POST 兜底的缺陷；
  - 提炼共享异步考试拉取管线 `fetchExamScheduleAsync`（五级学年学期 `xnxqid` 决议 + `xsksap_query` 元数据提取 + `GET`/`POST` 双通道自动兜底 + 回退学期二次重试），并同步赋能「仅同步本页 (考试)」；
  - 修复 `qiangzhi_parser.js` 中 `parseQiangZhiTeachingWeek` 学期下拉框包含前置 `"---请选择---"` 空选项时短路覆盖有效 `option[selected]` 的问题。

### Changed & Improved
- **增强强智教务考试表格 DOM 解析与跨 frame 容错 (`qiangzhi_parser.js`)**：
  - 优化 `parseQiangZhiExams` 跨同源 iframe 扫描逻辑，优先选择包含非空数据行的目标表格；
  - 严格过滤外层无表头或无数据行的布局嵌套 table；
  - 支持前 3 行动态扫描定位有效表头，自适应处理包含前置通知横幅或修饰行的复杂强智页面。

### Tests
- **解析器与注入测试套件扩充**：
  - Node.js JSDOM 回归测试扩充至 **20 项**（新增嵌套布局 table 过滤、前置横幅表头扫描与前置空选项下拉框学期识别断言）；
  - Flutter 自动化单元与组件测试套件保持 **96 项** 全绿，全面覆盖异步拉取管线与跨端桥接异常拦截断言。

## [2.3.0] - 2026-11-07

金花助手 `v2.3.0` 正式版发布！本版本为重大架构与可靠性升级：全面完成强智教务全量异步同步重构（彻底消除 UI 冻结）、千行核心界面单一职责解耦、异步桥接 `requestId` 生命周期隔离、四态缓存防误清纵深加固、学期基准跳变与课表原子确认保护，以及主密钥强一致校验与 Windows 撤回授权冷启动补偿擦除闭环。

### Added
- **双端原生消息桥接与全量异步同步架构**：
  - 打通 Android `JavascriptChannel('JinhuaBridge')` 与 Windows WebView2 `window.chrome.webview.postMessage` 原生通信通道，废除同步阻塞式 `XMLHttpRequest`，升级为 `fetch` + `AbortController` 异步拉取。
  - 支持阶段性同步进度实时透出（教学周识别、课表提取、学业成绩、考试安排），消除全量同步时的界面卡顿。
- **学期基准变更冲突检测与原子确认保护 (`ScheduleProvider` & `WebViewSyncCoordinator`)**：
  - 引入 `evaluateSemesterCalibration` 纯逻辑评估器：当校历起始日与顶栏周次反推存在 `>= 7` 天偏差，或与本地基准发生跨学期 / `>= 7` 天跳变时弹出二次确认对话框。
  - 确认流程前置至课表落盘之前：若用户选择「保持原设置」，同时保留原课表与原学期基准，杜绝新课表与旧开学日错位混用；仅识别到学期名而无周次时调用 `setSemesterNameOnly` 并准确提示手动校准。
- **工程质量门禁与构建校验增强**：
  - GitHub Actions 构建门禁扩展覆盖 `pull_request` 双端编译校验，Release 发布自动生成并附带 `SHA256SUMS.txt` 校验清单。
  - Flutter 自动化单元与组件测试扩充至 **96 项**（新增课表排布算法、异步桥接路由与超时取消、`success: false` 异常拦截、生命周期销毁、单飞防抖、四态缓存与密钥强校验回归套件）。

### Changed & Refactored
- **千行大页面单一职责解耦拆分**：
  - `WebViewLoginScreen`（1156 行 ➔ 218 行）拆分为平台适配器、同步协调器、导航地址栏与底部进度操作栏组件；页面加载状态（`isLoadingNotifier`）与数据同步状态（`isSyncingNotifier`）彻底解耦。
  - `ScheduleScreen`（1145 行 ➔ 380 行）拆分为纯函数排布算法、双端切周胶囊、空态引导、回到本周横幅、星期公历表头、13 节时间轴与单日网格列组件。
- **异步桥接请求生命周期隔离与精确路由 (`WebViewPlatformAdapter` & `ParserService`)**：
  - 引入全局递增 `requestId` 精准路由与 `window.__jinhuaAbortTask` 取消钩子，超时与已取消任务的迟到响应直接丢弃；在 Android/Windows 页面跨页跳转（排除 `#hash` 锚点变化）、刷新或销毁时主动取消挂起任务。
  - 全量同步（`syncAll`）强制通过独立异步请求拉取默认全量课表与成绩数据源，严禁直接读取当前浏览页 `document`，防止页面筛选态污染本地全量缓存。

### Fixed
- **纵深阻断异常响应误清空本地缓存**：
  - 桥接层第一时间拦截 `type == 'error'` 与 `parsed['success'] == false` 全局异常包；解析层将 `SyncModuleStatus.fromString` 默认回退收紧为 `SyncModuleStatus.error`，严格按四态语义仅在显式合法 `empty` 时清空对应模块旧缓存，`notLoggedIn` 与 `error` 始终保留本地历史缓存。
- **防抖自锁与页面销毁竞态修复**：
  - 修复非业务页智能提示弹窗过早记录冷却时间导致弹窗内「一键同步全部」被 3 秒冷却自锁拦截的问题，并增加单飞互斥锁。
  - 调整 `WebViewLoginScreen.dispose()` 释放顺序并补充 `isDisposed` 状态守卫，杜绝退出页面时向已销毁 `ValueNotifier` 写入触发异常。

### Security & Compliance
- **主密钥写后回读强一致校验 (`AppCryptoService`)**：
  - 首次生成主密钥写入系统安全存储后立即执行回读比对，若为空或不一致立即抛出 `CryptoKeyException` 并阻断未持久化临时密钥加密落盘，消除重启后永久解密死锁隐患。
- **Windows 撤回授权冷启动早期补偿擦除 (`LegalService`)**：
  - 针对运行期 WebView2 文件句柄占用场景，引入 `pendingWindowsWipeKey` 标记并在下次冷启动初始化 WebView2 前自动执行二次物理擦除。
- **合规文本 `2026-11-06.v7` 对齐**：
  - 更新《隐私政策》（`v7`）、《用户服务协议》与《开源软件致谢》，明确剪贴板仅按用户点击指令写入、不主动读取；客观区分 Android Keystore 硬件级托管与 Windows DPAPI 当前登录用户凭据隔离，并对齐 Windows `%APPDATA%` 真实存储路径与构建环境说明。

## [2.3.0-rc2] - 2026-11-07

本版本为 `v2.3.0` 第二候选发布版（Release Candidate 2），重点闭环异步桥接全局异常 `success: false` 拦截与四态缓存防误清纵深加固、页面销毁与 Windows 校内导航生命周期对齐、学期确认与新课表写入原子一致性以及合规文本精细化对齐。

### Fixed
- **彻底阻断全局脚本异常包 `success: false` 误判为 `empty` 清空本地缓存 (`WebViewPlatformAdapter` & `ParserService`)**：
  - 跨端桥接层在消息分发第一时间拦截 `parsed['success'] == false` 与 `type == 'error'` 异常包，以 `StateError` 拒绝挂起异步任务，彻底阻断异常结果流入业务解析流程。
  - 解析层纵深防御：严禁将缺失显式 `status` 的异常对象或未知状态默认判为 `empty`，`SyncModuleStatus.fromString` 默认回退值统一收紧为 `SyncModuleStatus.error`；`parseSyncAllResult`、`parseCourseSyncResult`、`parseGradesResult` 与 `parseExamsDetailedResult` 全面加固，任何携带 `success: false` 或异常诊断的载荷均严格判定为 `error` 状态并保留既有本地缓存。
- **页面销毁与同步生命周期安全闭环 (`WebViewSyncCoordinator` & `WebViewPlatformAdapter`)**：
  - 调整 `WebViewLoginScreen.dispose()` 销毁顺序为先释放原生平台适配器并取消挂起任务，再释放同步调度协调器。
  - `WebViewSyncCoordinator` 引入 `isDisposed` 状态守卫与 `_setSyncingState` 安全分发辅助方法，杜绝在同步请求执行中或页面关闭后读写已销毁 `ValueNotifier` 抛出异常。
  - Windows 端补齐校内链接点击跳转的主动任务取消：在 WebView2 URL 监听器中检测跨页导航（排除同页 `#hash` 锚点变化与首次启动加载），主动取消正在进行的同步任务，与 Android 行为严格对齐。
- **学期基准变更确认与新课表写入原子一致性 (`ScheduleProvider` & `WebViewSyncCoordinator`)**：
  - 重构 `_applyDetectedWeekCalibration` 评估确认流程并前置至写入本地课表之前：当检测到跨学期或开学日大幅跳变且用户选择「保持原设置」时，同时保留原课表与原学期基准，杜绝新课表与旧学期日期错位混用。
  - 修复未识别到开学日或周次但识别到新学期名称时误报“已自动对齐第 X 周”的问题；`ScheduleProvider` 补充 `setSemesterNameOnly`，提示用户手动校准开学日。

### Security & Compliance
- **合规文本客观措辞与跨端安全根密钥说明精细化对齐**：
  - 《用户服务协议》与《开源软件致谢》准确阐述跨平台安全根密钥托管形态：明确 Android 端为 Keystore 硬件级密钥库托管，Windows 端为 DPAPI 绑定当前登录用户凭据隔离。
  - 《隐私政策》收敛正文中少数绝对化修饰词为客观严谨的工程与密码学表述（防止系统备份通道导出、大幅降低离线明文泄露风险、使残留密文在密码学上失效不可还原、明确 Windows 端被占用缓存含下次冷启动补偿清理等）。保持合规门禁版本 `2026-11-06.v7` 不变。

## [2.3.0-rc1] - 2026-11-07

本版本为 `v2.3.0` 发布候选版（Release Candidate 1），完成异步同步生命周期隔离、防抖与四态缓存语义加固、学期基准跳变确认保护、主密钥写后强一致校验、Windows 撤回授权冷启动补偿擦除、隐私政策 `v7` 对齐以及 CI `SHA256SUMS.txt` 校验清单集成。

### Changed
- **异步桥接请求生命周期隔离与精确路由**：
  - `WebViewPlatformAdapter` 与 `ParserService` 引入全局递增 `requestId` 路由机制，跨端消息分发严格按 `requestId` 校验挂起请求，超时与已取消任务的迟到响应直接丢弃，彻底消除跨请求数据污染。
  - 建立统一的任务总超时预算与 `window.__jinhuaAbortTask` 尽力而为取消钩子，在页面跳转、刷新或销毁时主动取消正在运行的任务；超时文案明确区分“停止等待（迟到响应丢弃）”，避免虚假承诺底层网络立即中止。
  - 彻底解耦 WebView 页面加载状态（`isLoadingNotifier`）与数据同步状态（`isSyncingNotifier`），底部操作栏与 AppBar 进度感知独立分流，消除页面重绘意外解锁按钮的竞态隐患。
- **一键全量同步数据源隔离 (`ParserService.buildSyncAllInjectionScript`)**：
  - 课表与全量成绩始终通过异步 Fetch 独立拉取默认数据源，严禁读取当前浏览页 `document`，避免用户在成绩页或课表页筛选无数据学期时导致误清空本地全部历史数据。

### Fixed
- **同步弹窗一键同步全部防抖自锁修复 (`WebViewSyncCoordinator`)**：
  - 修复用户在非业务功能页点击同步时，因智能提示弹窗过早记录时间戳导致弹窗内点击“一键同步全部”被 3 秒冷却自锁拦截的问题；冷却检测移至实际任务执行点。
- **空数据与异常/未登录本地缓存语义对齐**：
  - 严格按四态语义处理本地存储：当前学期无数据（`empty`）时同步清空对应模块旧缓存；而未登录（`notLoggedIn`）或解析改版异常（`error`）时严格保留本地历史缓存并显著标注提示，阻断误清空风险。
- **学期基准日期大幅跳变与冲突确认保护 (`ScheduleProvider`)**：
  - 引入 `evaluateSemesterCalibration` 纯逻辑评估器，当检测到教学历起始日与顶栏当前周次反推存在 >= 7 天偏差，或新学期基准与本地已存基准发生跨学期 / >= 7 天大幅跳变时，弹出二次确认对话框，防止脏数据静默覆盖用户正常学期设置。

### Security & Compliance
- **主密钥写后回读强校验与异常隔离 (`AppCryptoService`)**：
  - 修复首次生成主密钥写入安全存储后回读为 `null` 时未校验的隐患，实现写后强一致校验；若回读为空或不一致立即抛出 `CryptoKeyException` 并阻止未持久化临时密钥落盘，消除重启永久解密死锁。
- **Windows 撤回授权冷启动补偿擦除 (`LegalService`)**：
  - 针对 Windows 桌面端运行期 WebView2 独占锁导致部分网络缓存无法立即物理删除的问题，引入 `pendingWindowsWipeKey` 标记与冷启动早期补偿擦除机制，并在下次启动未初始化 WebView2 前彻底清空残留。
- **合规协议与文档修订 (合规文本 `2026-11-06.v7`)**：
  - 《隐私政策》更新生效日期至 2026 年 11 月 6 日（`v7`）；澄清剪贴板仅在用户主动点击复制时按指令写入、不主动读取；精确区分 Android Keystore 硬件级与 Windows DPAPI 凭据隔离存储机制；修正 Windows 本地路径为 `%APPDATA%\Jinhua Assistant OpenSource Community\金花助手`。
  - `README.md` 与工程构建指南补充 Windows 构建 VS 2022 C++ ATL/MFC 组件要求，更新 Android 包体积说明（约 20 MB）。
  - CI/CD 流水线构建门禁扩展覆盖 PR 编译，Release 发布产物自动化生成 `SHA256SUMS.txt` 校验清单并随 Release 上传。

## [2.3.0-pre1] - 2026-11-05

本版本为 `v2.3.0` 首个开发预览版（Developer Preview 1），重点完成全量教务同步全异步架构重构以及千行核心界面的模块化解耦拆分，彻底消除大同步时的 UI 冻结现象，并大幅提升工程代码健康度与可维护性。

### Added
- **跨端原生消息通道与全量异步同步架构**：
  - 在 `WebViewPlatformAdapter` 中打通双端原生通信桥梁（Android 原生 `JavascriptChannel('JinhuaBridge')` 与 Windows WebView2 原生 `window.chrome.webview.postMessage`）。
  - 支持阶段性同步进度实时分发与界面感知（动态呈现教学周识别、课表提取、学业成绩与考试安排进度），消除大同步过程中的 UI 冻结与操作阻滞。
- **模块化排布算法与单元测试套件**：
  - 新增 `schedule_layout_test.dart` 8 组核心用例，全方位断言多课程动态分栏、智能聚类排布、活跃周次优先及邻近度排序规则。

### Refactored
- **强智解析层异步化升级 (`ParserService`)**：
  - 彻底废除同步阻塞式 `XMLHttpRequest`，全面升级为基于原生 `fetch` 与 `AbortController` 20 秒超时保护的异步拉取（`fetchHtmlAsync` 与 `fetchHtmlAsyncPost`）。
  - 同步脚本支持桥接通知与直接返回值双轨兼容。
- **千行大页面单一职责解耦拆解**：
  - **`WebViewLoginScreen` (1156 行 ➔ 198 行)**：解耦为 `webview_constants.dart`（常量与业务路由枚举）、`webview_platform_adapter.dart`（双端生命周期与桥接通道）、`webview_sync_coordinator.dart`（同步业务编排与弹窗）、`webview_nav_bar.dart`（导航与地址条）与 `webview_bottom_bar.dart`（操作栏与进度指示）。
  - **`ScheduleScreen` (1145 行 ➔ 380 行)**：解耦为 `schedule_types.dart`（布局项模型与纯函数排布算法）、`week_switcher_capsule.dart`（双端周次切换胶囊）、`schedule_empty_guide.dart`（无课表空态引导）、`week_status_banner.dart`（非本周回到本周提醒条）、`weekday_header.dart`（星期与公历日期表头）、`section_timeline.dart`（13 节次时间轴）与 `schedule_day_column.dart`（单天网格与课程并列定位卡片）。

## [2.2.0] - 2026-11-05

金花助手 `v2.2.0` 正式版发布！本版本为重大可靠性与安全性升级，全面加固端侧数据生命周期、引入强智 DOM 解析层离线回归测试套件、构建同步三态可观测诊断与数据自愈闭环、并封堵 WebView 与安全存储多处边界隐患。

### Added
- **DOM 解析器离线自动化回归测试套件 (`parser_test/`)**：
  - 基于 Node 24 原生测试运行器与 JSDOM 构建 18 组核心用例，覆盖课表双容器过滤、4 节连排、表尾大跨度备注行阻断、五级制/二级制成绩折算、无座位号考试日程与登录负例。
  - 全面集成至 GitHub Actions CI 质量门禁流水线。
- **全量同步三态/四态可观测诊断**：
  - 建立 `SyncModuleStatus` 可观测模型，明确区分成功（`ok`）、当前学期无数据（`empty`）、统一身份认证未登录（`notLoggedIn`）与改版/解析异常（`error`）。
  - 增强未登录嗅探能力，自动识别 CAS 金智认证重定向特征并在同步完成弹窗中逐项展示诊断状态与错误摘要。
- **解密失败可见化与数据自愈闭环 (`DecryptionErrorView`)**：
  - 当设备密钥变更或本地密文损坏时，界面直观提示异常原因，提供“重新同步”与“一键重置损坏数据并重置主密钥”两条恢复通路，无需重新签署法律协议。
- **课程详情周次矩阵动态上限**：
  - 弹窗矩阵支持动态上限 `max(20, currentWeek, ...weeks)`，消除教学周超过 20 周时被截断的问题。

### Security & Privacy
- **内存生命周期严格闭环**：
  - 撤回知情同意（《个人信息保护法》第 15 条）与重置损坏数据时，同步调用全量 Provider 的 `clearAll()` 彻底销毁内存状态与错误标记，杜绝界面残留。
- **主密钥安全存储与单飞死锁修复**：
  - 修复首次写入安全存储时吞异常问题，增加写入回读校验与真实异常重抛，阻止未持久化临时密钥加密落盘；修复 Single-Flight 机制在异常时的死锁问题，允许失败后安全重试。
- **WebView 安全与脚本注入 Origin 守卫**：
  - 修复 `WebViewLoginScreen.isAllowedUrl` 空 Host 漏洞，严格限制 `*.xaut.edu.cn` HTTPS 白名单并增加 Windows 拦截即时 `_winController.stop()`。
  - 为 5 个注入解析脚本头部增加 `_originGuardJs` 严格校验 `proto === 'https:'` 与 `host.endsWith('.xaut.edu.cn')`，彻底封堵导航竞态与恶意外跳。
  - 脚本执行增加 30 秒硬超时保护，防范校内教务接口冻结。
- **Windows 桌面端撤回清理路径更正**：
  - 更正为真实的 `getApplicationSupportDirectory` 目录（`%APPDATA%\Jinhua Assistant OpenSource Community\金花助手`），并自动递归清理文件。
- **敏感数据脱敏**：
  - 移除安全日志中密钥的十六进制字符串插值，测试用例与样本数据全面剥离教师姓名等个人信息。

### Fixed
- **课表冷启动同步时间保护**：
  - 修复每次启动无条件将「上次同步时间」篡改为当前时间的缺陷，仅在去重数据确有变动时静默回写，保持同步时间戳准确。
- **全量同步跨 iframe 探测**：
  - 预检课表、成绩、考试表格统一改用跨 frame 搜索函数 `findTableAcrossFrames`，消除子页面嵌套 iframe 时的误报改版错误。
- **考试查询学期参数兜底**：
  - 优先取下拉框显式选中的学期或当前教学周学期，兜底取成绩列表中字典序最大的最新学期，避免盲目取首项导致高年级考试列表为空。
- **复杂单/双周混合格式解析**：
  - `qiangzhi_parser.js` 与 Dart 侧统一升级为基于子段的单双周判定与向前继承解析算法（覆盖 `"1-4单周,5-8周"`、`"1-3,5-7单周"`、`"1-8单周,9-16双周"` 等）。

### Changed
- 统一成绩同步弹窗与成绩界面的 GPA/学分数据源为 Dart 侧 `gradesProvider.overallSummary` 计算口径，并清理废弃的 `xaut_cached_grade_summary` 冗余写入。
- 优化考试模型（`ExamItem`）时间解析性能，采用 `Expando` 弱引用缓存时间正则解析结果，降低高频重复正则开销。
- Android `release` 构建类型在无签名密钥配置时优雅回退至 `debug` 签名，保证非发版分支的 CI 编译产物不报错。

## [2.2.0-rc2] - 2026-11-05

本版本为 `v2.2.0` 候选发布版（Release Candidate 2），全面加固端侧数据生命周期状态管理、完善主密钥单飞恢复与写入校验、增强跨 iframe 与单双周解析鲁棒性，并补齐 Windows 端撤回授权真实路径清理。

### Security & Privacy
- 修复撤回知情同意及重置损坏数据后的内存状态残留：调用 `LegalService.revokeAndClearAll()` 与 `StorageService.resetCorruptedData()` 时，同步调用全量 Provider 的 `clearAll()` 彻底清空内存，杜绝界面残留。
- 加固主密钥安全存储与单飞恢复：修复主密钥写入失败时吞掉真实存储异常的隐患，增加写入回读校验与真实异常重抛；修复 Single-Flight 机制在异常时的死锁问题，确保异常后可正常重试。
- 注入脚本顶层 Origin 安全守卫：为 5 个注入解析脚本头部增加严格的协议（`https:`）与域名后缀（`*.xaut.edu.cn`）运行时自检，从 JS 底层阻断导航竞态与恶意外跳。
- 修正 Windows 桌面端撤回授权数据清理路径：更正为真实的 `getApplicationSupportDirectory` 目录（`%APPDATA%\Jinhua Assistant OpenSource Community\金花助手`）并自动递归清理文件，兼容无原生环境的测试。

### Fixed
- 修复课表冷启动无条件篡改「上次同步时间」的缺陷：增加 `updateSyncTime` 可选控制，启动时若去重规范化后数据无变动则不回写，保持同步时间戳准确。
- 修复全量一键同步脚本在子页面触发时未跨 `iframe` 探测表格导致误报改版错误的问题：预检统一改用跨 frame 搜索函数 `findTableAcrossFrames`。
- 修复考试安排查询学期参数兜底错误：优先取下拉框显式选中的学期或当前教学周学期，最后兜底取成绩列表中字典序最大的最新学期，避免盲目取首项导致高年级考试列表为空。
- 修复单/双周混合格式（如 `"1-4单周,5-8周"`、`"1-3,5-7单周"`）解析缺陷：`qiangzhi_parser.js` 与 Dart 侧统一升级为基于子段的单双周判定与向前继承解析算法。

### Changed
- 统一成绩同步弹窗与成绩界面的 GPA/学分数据源：弹窗直接使用 Dart 侧 `gradesProvider.overallSummary` 计算口径，并清理废弃的 `xaut_cached_grade_summary` 冗余写入字段。
- 课程详情弹窗周次矩阵支持动态上限（`max(20, currentWeek, ...weeks)`），消除大于 20 周时周次被截断的问题。
- 优化考试模型（`ExamItem`）时间解析性能：采用 `Expando` 弱引用缓存时间正则解析结果，大幅降低列表排序与状态演算中的重复正则消耗。
- Android `release` 构建类型在无签名密钥配置时优雅回退至 `debug` 签名，保证非发版分支的 CI 编译产物不报错（发版 Tag 仍保持 SHA-256 证书强校验）。

## [2.2.0-rc1] - 2026-11-04

本版本为 `v2.2.0` 候选发布版（Release Candidate 1），重点实现强智教务同步结果三态可观测性诊断、未登录自动嗅探，以及本地落盘数据解密失败可见化与数据自愈恢复闭环。

### Added
- 建立全量同步三态/四态可观测模型（`SyncModuleStatus`）：严格区分成功（`ok`）、当前学期无数据（`empty`）、统一身份认证未登录（`notLoggedIn`）与改版/解析异常（`error`）。
- 增强教务未登录嗅探能力：静默抓取时能自动识别 CAS 金智认证重定向特征（`authserver/login`、`casLoginForm`），并在同步时优先提示完成登录。
- 新增解密失败用户可见化与数据自愈恢复组件（`DecryptionErrorView`）：当设备安全密钥变更或密文损坏时，课表、成绩与考试界面直观提示异常原因，提供“重新同步”与“一键重置损坏数据并重置主密钥”两条恢复通路（无需重新通读法律协议）。
- 新增针对同步三态反序列化与 Provider 解密自愈流程的自动化单元测试。

### Reliability
- 修复 `StorageService.loadCourses` 吞掉 `CryptoException` 的缺陷，解密异常向上透出至业务层，杜绝损坏时静默展示空课表造成的误解。
- 为 WebView 脚本执行硬拦截门禁增加 30 秒超时保护，防范校内教务接口无响应时界面永久冻结。

### Changed
- 重构全量同步完成与异常弹窗：逐行明确展示课表、教学周、成绩、考试各个模块的细化诊断状态与错误摘要。

## [2.2.0-pre1] - 2026-11-04

本版本为 `v2.2.0` 开发预览版（Preview 1），重点建立强智教务解析层离线自动化测试基准、加固内嵌 WebView 白名单与执行隔离，并消除加密异常日志中的敏感数据暴露面。

### Added
- 新增根目录 `parser_test/` 测试套件，内建 6 组完全合成脱敏的 DOM Fixtures（覆盖双容器过滤、二维码节点剥离、4 节连排、表尾大跨度备注行阻断、五级制/二级制成绩折算、无座位号考试日程与统一身份认证登录负例）。
- 基于 Node 24 原生 `node:test` + JSDOM 实现 13 项强智核心 DOM 解析用例全自动化断言。
- GitHub Actions CI/CD 工作流（`.github/workflows/ci_cd.yml`）在代码质量门禁（`quality_check`）中接入 Node 24 环境、npm 依赖缓存与 `node --test` 回归测试。
- 新增 `WebViewLoginScreen.isAllowedUrl` 专属安全单测（`test/webview_security_test.dart`），全方位覆盖空 Host、钓鱼仿冒域名、明文 HTTP 协议降级等边界场景。

### Security
- 修复 `WebViewLoginScreen.isAllowedUrl` 中空 Host 被意外放行的逻辑漏洞，严格限定仅放行有效校内 HTTPS 域名及内核空白页。
- 增强 Windows 端 WebView 导航拦截，触发非白名单拦截时先调用 `_winController.stop()` 立即终止当前加载。
- 建立统一的 `_safeExecuteScript` 注入门禁，在执行任何教务提取脚本前强制校验页面白名单，非校内页面一律禁止注入脚本。
- 脱敏 `AppCryptoService.getMasterKey` 与 `AppCryptoService.decrypt` 中的异常提示文本，移除私钥明文与加密载荷的字符串插值。

### Changed
- 生产解析脚本 `qiangzhi_parser.js` 引入跨环境文本提取函数 `getNodeText`，平滑兼容 Node JSDOM 与双端 WebView 浏览器环境。
- 脱敏 `test/schedule_dedup_test.dart` 中的单测教师姓名数据，统一对齐为教学化名。

## [2.1.2] - 2026-11-03

本版本只调整工程与发布流程，App 功能与数据处理行为没有变化。

### Added
- 新增仓库根目录 `CHANGELOG.md`，按 Keep a Changelog 1.1.0 规范归档各版本变更记录。
- GitHub Release 正文改为自动取自 `CHANGELOG.md` 中对应版本的段落；如果缺少该版本段落，发布流程会直接失败。
- CI 在打 tag 时校验 tag 版本号与 `pubspec.yaml` 中的版本号一致，不一致就中止构建。
- 新增单元测试，校验应用内显示的版本号（`LegalService.appVersion`）与 `pubspec.yaml` 保持一致。

### Changed
- 更新 `xaut_app/pubspec.yaml` 的 `description` 字段，移除脚手架默认占位符，对齐项目定位与非官方声明。
- CI 固定 Flutter 版本为 `3.47.8`，与本地开发环境一致。
- CI 运行环境由 `ubuntu-latest` / `windows-latest` 固定为 `ubuntu-24.04` / `windows-2025`。
- CI 依赖的 GitHub Actions 升级到 Node 24 运行时版本（`checkout@v5`、`upload-artifact@v7`、`download-artifact@v8`、`action-gh-release@v3`），消除 Node 20 弃用告警。
- 导出的 `.ics` 文件中 `PRODID` 的版本号改为直接引用应用版本常量，不再需要每次发版手动修改。
- 同步更新 `README.md` 中的 Flutter/Dart SDK 最低版本要求（Flutter >= 3.47.0 / Dart >= 3.13.7）与工程目录树说明。

## [2.1.1] - 2026-11-02

### Added
- 在 `THIRD_PARTY_NOTICES.md` 与内置开源致谢文档中新增第 4 节，完整公示 10 项纯本地 Flutter/Dart 开源依赖组件及其许可证类别（MIT / BSD-3-Clause）。
- 在 `README.md` 确立并归档 `Pre -> RC -> Official Release` 三阶段版本发布流转规范。

### Changed
- 更新《隐私政策》与《用户服务协议》，补充 AES-256-GCM 硬件级落盘加密、撤回同意密码学粉碎及 RFC 5545 系统日历（`.ics`）导出范围说明（明确课表与考试支持 `.ics` 导出，成绩仅限应用内查看与核对）。
- 更新 `SECURITY.md` 安全维护支持矩阵，将主干支持对齐至 `v2.1.x`。
- 加固 GitHub Actions CI/CD 发布工作流（`.github/workflows/ci_cd.yml`），根据 Tag 名称动态设置 `prerelease` 与 `make_latest`，防止预发布版本覆盖正式版 `Latest` 标识。

### Fixed
- 修正 `WebViewLoginScreen` 考试日程同步完成弹窗中的遗留文案，移除不实“座位号”字样，如实提示“已自动提取考试时间与考场教室”，并同步清理单测模拟数据。
- 修正历史 Release 下载说明中的 Windows 可执行文件名描述，统一对齐为实际产物 `jinhua_assistant.exe`。

## [2.1.0] - 2026-11-02

### Added
- **RFC 5545 标准系统日历导出（`.ics`）**：
  - 支持将整学期课程表（按活跃教学周展开）与期末考试安排（校区 + 考场教室，不含座位号）导出为 `.ics` 日历文件；
  - 内置标准 `Asia/Shanghai`（UTC+8）时区定义、确定性稳定业务 `UID`、`SEQUENCE:0` 与 `LAST-MODIFIED` 属性；
  - 实现严格的 RFC 5545 §3.1 75 字节 UTF-8 安全折行机制，兼容苹果日历、各大 Android 厂商系统日历、Outlook 与 Google 日历；
  - 支持自定义课前（15 分钟 / 30 分钟 / 1 小时）与考前（2 小时 / 1 天）`VALARM` 提醒，支持系统分享、保存本地文件与复制源码。

### Changed
- 精确收窄《隐私政策》第七条关于复制权与可携带权的表述，如实阐明导出文件为明文且脱离应用沙盒保护，撤回同意或卸载应用不会自动删除外部副本；合规协议版本升级至 `2026-11-02.v6`。

### Security
- **全量学业数据 AES-256-GCM 硬件级落盘加密（Encryption at Rest）**：
  - 课表日程、成绩与 GPA 汇总、期末考试安排全部采用 AEAD AES-256-GCM 信封加密（`ENC:v1:<Nonce>:<CiphertextWithTag>`），支持旧版明文缓存无感透明升级；
  - 加密根密钥通过 `flutter_secure_storage` 托管于 Android Hardware Keystore 与 Windows DPAPI / 凭据管理器；
  - 引入 Single-Flight 单飞锁消除冷启动多模块并发初始化主密钥的竞态条件，区分硬件读取异常与首次安装空值以防误覆盖主密钥；
  - 撤回知情同意时执行 `destroyMasterKey()` 密码学粉碎（Crypto-Shredding），彻底销毁主密钥。

## [2.0.3] - 2026-11-01

### Added
- 在《隐私政策》中补充个人信息可携带权条款说明。

### Fixed
- 修正文档中 Android APK 包体积的事实描述偏差（约 19.4 MB）。
- 撤回同意清理缓存时保留应用缓存根目录本身，仅清空目录内部子项，避免部分系统环境下根目录重建异常。

### Security
- 强化内嵌 WebView 导航安全拦截，强制校验 `HTTPS` 协议与 `xaut.edu.cn` 校内合法域名白名单。

## [2.0.2] - 2026-11-01

### Changed
- 升级合规协议版本号至 `2026-11-01.v4`，确保隐私条款更新后自动触发存量用户重新确认。

### Fixed
- 在 Android Gradle 打包配置中显式排除第三方 AAR 携带的冗余非 arm64 原生库（`armeabi-v7a`、`x86`、`x86_64`），保持纯 `arm64-v8a` 产物精简。

### Security
- 在 Android 原生侧增加 `WebStorage.getInstance().deleteAllData()` 与 Cookie 深度清理通道，确保撤回授权时彻底清除 DOM Storage 会话残留。

## [2.0.1] - 2026-10-31

### Fixed
- 修复 `LicensePage` 开源许可证页面展示的应用版本号未与 `LegalService.appVersion` 同步的问题。

## [2.0.0.beta3] - 2026-10-31

### Added
- 完善多端知情同意撤回时的本地缓存、数据库与 Cookie 清理机制，细化《隐私政策》中的用户法定权利章节。

### Changed
- Android Release 构建限定单架构 `arm64-v8a`，并显式启用 v1 / v2 / v3 全签名方案。

### Security
- 在 GitHub Actions 发布流水线中集成 `apksigner` 签名校验与官方发布证书 SHA-256 指纹强制核验，阻断 Debug 证书或未授权签名包发布。

## [2.0.0.pre1] - 2026-10-31

### Added
- 初始开源版本发布（GPL-3.0 许可证），支持 Android 与 Windows 双端原生运行。
- 实现强智教务系统内嵌官方网页登录与一键并发同步（课表、成绩、考试安排）及当前教学周自动识别校准。
- 实现课表「仅本周 / 所有周」视图切换、同节次冲突课程叠层展示、左右滑动翻周及固定 6 大节 / 13 小节时间轴。
- 实现分学期 / 累计动态加权平均分与 GPA 演算（兼容五级制与二级制成绩）及考试倒计时智能排序。
- 内置离线《用户服务协议》《隐私政策》《免责声明》与首次启动强制阅读知情同意门禁（`LegalGateScreen`）。

[Unreleased]: https://github.com/korty258/xaut-assistant/compare/v3.1.0...HEAD
[3.1.0]: https://github.com/korty258/xaut-assistant/compare/v3.0.0...v3.1.0
[3.1.0-rc1]: https://github.com/korty258/xaut-assistant/compare/v3.1.0-pre1...v3.1.0-rc1
[3.1.0-pre1]: https://github.com/korty258/xaut-assistant/compare/v3.0.0...v3.1.0-pre1
[3.0.0]: https://github.com/korty258/xaut-assistant/compare/v2.4.2...v3.0.0
[3.0.0-rc2]: https://github.com/korty258/xaut-assistant/compare/v3.0.0-rc1...v3.0.0-rc2
[3.0.0-rc1]: https://github.com/korty258/xaut-assistant/compare/v3.0.0-pre4...v3.0.0-rc1
[3.0.0-pre4]: https://github.com/korty258/xaut-assistant/compare/v3.0.0-pre3...v3.0.0-pre4
[3.0.0-pre3]: https://github.com/korty258/xaut-assistant/compare/v3.0.0-pre2...v3.0.0-pre3
[3.0.0-pre2]: https://github.com/korty258/xaut-assistant/compare/v3.0.0-pre1...v3.0.0-pre2
[3.0.0-pre1]: https://github.com/korty258/xaut-assistant/compare/v2.4.2...v3.0.0-pre1
[2.4.2]: https://github.com/korty258/xaut-assistant/compare/v2.4.1...v2.4.2
[2.4.1]: https://github.com/korty258/xaut-assistant/compare/v2.4.0...v2.4.1
[2.4.0]: https://github.com/korty258/xaut-assistant/compare/v2.3.8...v2.4.0
[2.4.0-rc1]: https://github.com/korty258/xaut-assistant/compare/v2.4.0-pre3...v2.4.0-rc1
[2.4.0-pre3]: https://github.com/korty258/xaut-assistant/compare/v2.4.0-pre2...v2.4.0-pre3
[2.4.0-pre2]: https://github.com/korty258/xaut-assistant/compare/v2.4.0-pre1...v2.4.0-pre2
[2.4.0-pre1]: https://github.com/korty258/xaut-assistant/compare/v2.3.9-rc5...v2.4.0-pre1
[2.3.9-rc5]: https://github.com/korty258/xaut-assistant/compare/v2.3.9-rc4...v2.3.9-rc5
[2.3.9-rc4]: https://github.com/korty258/xaut-assistant/compare/v2.3.9-rc3...v2.3.9-rc4
[2.3.9-rc3]: https://github.com/korty258/xaut-assistant/compare/v2.3.9-rc2...v2.3.9-rc3
[2.3.9-rc2]: https://github.com/korty258/xaut-assistant/compare/v2.3.9-rc1...v2.3.9-rc2
[2.3.9-rc1]: https://github.com/korty258/xaut-assistant/compare/v2.3.8...v2.3.9-rc1
[2.3.8]: https://github.com/korty258/xaut-assistant/compare/v2.3.7...v2.3.8
[2.3.7]: https://github.com/korty258/xaut-assistant/compare/v2.3.6...v2.3.7
[2.3.6]: https://github.com/korty258/xaut-assistant/compare/v2.3.5...v2.3.6
[2.3.5]: https://github.com/korty258/xaut-assistant/compare/v2.3.4...v2.3.5
[2.3.4]: https://github.com/korty258/xaut-assistant/compare/v2.3.3...v2.3.4
[2.3.3]: https://github.com/korty258/xaut-assistant/compare/v2.3.2...v2.3.3
[2.3.2]: https://github.com/korty258/xaut-assistant/compare/v2.3.1...v2.3.2
[2.3.1]: https://github.com/korty258/xaut-assistant/compare/v2.3.0...v2.3.1
[2.3.0]: https://github.com/korty258/xaut-assistant/compare/v2.2.0...v2.3.0
[2.3.0-rc2]: https://github.com/korty258/xaut-assistant/compare/v2.3.0-rc1...v2.3.0-rc2
[2.3.0-rc1]: https://github.com/korty258/xaut-assistant/compare/v2.3.0-pre1...v2.3.0-rc1
[2.3.0-pre1]: https://github.com/korty258/xaut-assistant/compare/v2.2.0...v2.3.0-pre1
[2.2.0]: https://github.com/korty258/xaut-assistant/compare/v2.1.2...v2.2.0
[2.2.0-rc2]: https://github.com/korty258/xaut-assistant/compare/v2.2.0-rc1...v2.2.0-rc2
[2.2.0-rc1]: https://github.com/korty258/xaut-assistant/compare/v2.2.0-pre1...v2.2.0-rc1
[2.2.0-pre1]: https://github.com/korty258/xaut-assistant/compare/v2.1.2...v2.2.0-pre1
[2.1.2]: https://github.com/korty258/xaut-assistant/compare/v2.1.1...v2.1.2
[2.1.1]: https://github.com/korty258/xaut-assistant/compare/v2.1.0...v2.1.1
[2.1.0]: https://github.com/korty258/xaut-assistant/compare/v2.0.3...v2.1.0
[2.0.3]: https://github.com/korty258/xaut-assistant/compare/v2.0.2...v2.0.3
[2.0.2]: https://github.com/korty258/xaut-assistant/compare/v2.0.1...v2.0.2
[2.0.1]: https://github.com/korty258/xaut-assistant/compare/v2.0.0.beta3...v2.0.1
[2.0.0.beta3]: https://github.com/korty258/xaut-assistant/compare/v2.0.0.pre1...v2.0.0.beta3
[2.0.0.pre1]: https://github.com/korty258/xaut-assistant/releases/tag/v2.0.0.pre1
