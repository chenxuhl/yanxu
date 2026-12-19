# AGENTS.md — 言序（yanxu）导航指针

## 命令

- 测试 `flutter test`（232 个，全绿是放行标准）；静态 `flutter analyze`
- merge PR 前先 `gh pr checks` 等 CI 绿——CI 红不合并（2026-12-03 起红着三天没人看的事故后立规）
- 素材管线 `python tools/build_materials.py`（txt→materials.json，重跑前素材在 assets_src/texts/<分类>/）
- 题库生成 `python tools/build_topics.py`（无需 key；`--llm-expand` 补足需 `SILICONFLOW_API_KEY`；`--hot` 热榜保鲜批——抓 60s API 微博/知乎热榜 + LLM 改写进时事观点，每批≤5 保 2 批，无 flag 重建不丢批，`--dry-run` 只抓榜不调 LLM，`--self-test` 纯逻辑自检）
- 发版：改 `pubspec.yaml` `version: X.Y.Z+N` → commit 推 master → 打 tag `git tag -a vX.Y.Z -m "..." && git push origin vX.Y.Z` → `.github/workflows/release.yml` 在 CI 构建 APK 并挂 GitHub Release（`--split-per-abi` 分 ABI：`yanxu-vX.Y.Z-arm64-v8a.apk` 主包 + `yanxu-vX.Y.Z-armeabi-v7a.apk` 老设备 + `SHA256SUMS.txt`；勿回退 universal fat APK，59.5MiB 下载慢）。CI 是唯一权威路径（含签名指纹校验）；`python tools/release.py --publish` 仅应急用（本地包无指纹校验）。改 release.yml 或 android 构建配置时：推送前先本地 `flutter build apk --release` 预验一遍——另一会话曾 6 连 CI fix（Gradle 9 DSL/AGP 类路径/-P 注入/storeFile 相对路径），大半本地可拦
- **签名（2026-12-15 定案，勿动）**：统一签名钥匙入库在 `android/yanxu.keystore`（debug 标准凭据 androiddebugkey/android，公开非机密），debug 与 release 全部走它——任何机器任何路径打出的包同签名（SHA-256 `547d2511...`），覆盖安装链不断；CI `release.yml` 构建后自动校验指纹，不一致即拦截不发。曾发生：CI 用独立 keystore 出的 v0.17.0 无法覆盖安装老包，删 tag 重发修复；本地 `android/key.properties`（正式签名）路径保留但**勿启用**——启用即换签名丢用户数据
- 提交钩子：新 checkout 先 `python tools/install-hooks.py` 安装（`.git/hooks/pre-commit` 不随 clone 走）；装了才跑 UTF-8/BOM 检查 + 排版刻度门（tools/check_typography.py，页面/组件禁裸 fontSize 与裸 w700，刻度唯一来源 AppTypography）+ analyze error 门。CI 也跑 check_utf8 --all 与 check_typography（本机漏装也能拦）
- 分支工作纪律：每完成一个红-绿循环就 `git commit` 并 `git push` 一次；上下文将尽先 commit+push 保产出（2026-12-14 implement-spec 轮 T3/T4 两次上下文耗尽险丢产出的教训）；解不动的测试问题超过 15 分钟停手报告，别空转探索

## 自绘图标族（app_icons.dart）

- 笔画宽度必须是 24 网格常量（strokeWidth=2，靠 canvas.scale 缩放）——乘 scale 会双重缩放，笔画粗细随渲染尺寸漂移（13px 发丝/48px 粗棒，即"不协调"根因）
- AppIcon 勿内包 Center/UnconstrainedBox：InputDecorator.prefixIcon 的 min 约束会连带 hint 消失；尺寸钳制用调用方的 `prefixIconConstraints`
- 测试找图标用 `appIcon(AppIcons.x)`（test 侧 helper，按 IconDef identical 匹配），IconDef 是 static final 单例

## 中文文件改动红线

PowerShell 的 `Get-Content | -replace | Set-Content` 会无声毁掉含中文的文件（PS 5.1 按 ANSI 重编码）。改 .dart/.md 用 Edit 工具或 python；pre-commit 会拦，别浪费一轮提交。

## 测试环境的平台 mock（写测试直接抄）

- record 录音插件：MethodChannel `com.llfbandit.record/messages`；mock 方法 `hasPermission`→true、`start`→true、`pause`/`resume`/`dispose`→null、`stop`→路径字符串
- record 的 `onAmplitudeChanged` 内部是 Timer.periodic——widget 测试里会挂死 pumpAndSettle；涉及录音的测试必须 override `ampSamplingProvider`=false（v0.12 教训）
- 模拟器起后**不要**跑 `adb kill-server`：emulator 与 adb 守护进程的握手会断，`wait-for-device` 永挂（boot 完也不报告）；救法 `adb start-server`
- path_provider：MethodChannel `plugins.flutter.io/path_provider` → 返回临时目录字符串
- widget 测试里 pump 推进的是虚拟时钟，**Duration.now 不跟 fake 钟走**；时长类测试必须 override `clockProvider`（时序类的曾因缺它白查一轮）
- **asset mock 跨 testWidgets 会失灵**（v0.10.4 教训）：同文件前一个用例设过 `setMockMessageHandler('flutter/assets',…)` 后，后续用例里 channel 消息可能永不应答 → 依赖 asset 的 provider 永远 loading → 处方卡 spinner 永动 → `pumpAndSettle` 挂死；页级 widget 测试要素材/题库时**直接 override `materialsProvider`/`topicsProvider`**，别依赖 asset mock（home_widget_test 进度卡用例即此写法）
- **任何读 SharedPreferences/DB/asset 的 provider 被页面消费时，挂载该页面的 widget 测试必须 override 它**（真 provider 在虚拟时钟下不落地 → pumpAndSettle 挂死，v0.16.2 轮 weaknessProfileV2Provider 教训）；新增 provider 的 PR 顺手给现有页面测试补 override
- **任何读 SharedPreferences/DB/asset 的 provider 被页面消费时，挂载该页面的 widget 测试必须 override 它**（真 provider 在虚拟时钟下不落地 → pumpAndSettle 挂死，v0.16.2 轮 weaknessProfileV2Provider 教训）；新增 provider 的 PR 顺手给现有页面测试补 override

## 模拟器（Orca emulator 子命令）

- 起不来先杀残留：`Get-Process | ? {$_.ProcessName -match "qemu|emulator"} | Stop-Process -Force`——残留 qemu 会触发「multiple emulators same AVD」Fatal
- **orca emulator attach 已证实会让 AVD 中途死（wifi_mode None）——绕过直启**：`& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd lifepilot-test -no-snapshot -no-audio -no-window -no-boot-anim`，然后 `adb wait-for-device` + 轮询 `sys.boot_completed`
- adb input text 只支持 ASCII（中文不可）；中文文案验证走截图判读，输入内容可用英文占位
- 模拟器会无征兆崩（input 序列中 device 消失、qemu 进程没了）：直接重启直启再等 boot；boot 轮询命令输出丢失就重查 sys.boot_completed
- tap 前先 `uiautomator dump` 拿目标 clickable bounds 精确定位（debug 包可用），勿按截图坐标换算盲试——曾盲试 3 次才点中；dump 拿不到再退回截图换算
- 冷启动 8 分钟级；`orca emulator attach` 内置等待较短，超时≠失败，冷启动后 attach
- release 包不可 `run-as`（not debuggable）；真机截图用 `adb shell screencap -p /sdcard/x.png` + `adb pull`（PS 重定向 `>` 会毁 PNG 字节流）；模拟器上 `screencap -p /sdcard/x.png` 可能报 usage 拒路径——用 `adb exec-out screencap -p > x.png`（git-bash 重定向二进制安全，2026-12-03 实测）
- 从 app 数据里拿东西（key/偏好设置）：`adb backup` 对 targetSdk 31+ 返回空档（Android 12+ 限制，2026-12-07 实测 47 字节空文件）——模拟器 `adb root` 后直读 `/data/data/<pkg>/shared_prefs/`
- adb shell 带 POSIX 路径参数会被 git-bash MSYS 转译（`/sdcard` → Git 安装目录），写成 `//sdcard/...` 绕过；Windows python 不认 `/tmp` 等 MSYS 路径，adb pull 与读文件统一落 cwd 相对路径（2026-12-07 实测）
- Release 的 Flutter 页面不上报文本到无障碍树（ax dump 只有 contentDesc 碎片）——验证页面前先 `adb shell dumpsys activity | grep mCurrentFocus` 确认路由，再截图判读；误判页面曾浪费一整轮排查

## 架构决策（背后原因见 docs/superpowers/specs 与 IDEAS.md）

- `GLOSSARY.md`：产品领域词汇唯一来源——能力维度/弱点画像/处方等术语以它为准，写评审或改选题逻辑前必读
- `docs/design-audit-20261203.md`：全 app 设计评审报告（P1~P3 分级）——做 UI 改动前先对照，修完复检对应屏
- `docs/adr/ADR-0001-重构触发条件.md`：任何内部质量重构提议前必读——只为搭车或阻塞开轮，不为内部质量单独开轮
- `docs/adr/ADR-0002-跟读不做TTS范音.md`：动跟读 tab 或考虑加音频前必读——跟读定位脱敏+流利度，不引入 TTS
- 录音会话时长唯一公式在 RecordingSession（lib/data/recording_session.dart），reader 与即兴/排练会话共用（2026-12-08 架构巡检轮收编了会话页手写副本；振幅采样也内化在该 module，测试环境经 ampSamplingProvider 关）
- 深色模式（2026-12-08 轮）：颜色令牌唯一来源 AppPalette（ThemeExtension，亮/暗双实例），页面一律 `context.palette.x`，禁止直引 AppPalette 静态实例（pre-commit 有守卫）；主题构造集中在 main.dart `yanxuTheme(Brightness)`，跟随系统（ThemeMode.system，无设置项）
- 派生缓存唯二失效点 = dbAttemptsProvider / dbRecordingsProvider（providers.dart）：画像/短板/进度/计数/各列表全部 watch 派生，新增落库点只 invalidate 这两个，不得单独失效派生 provider（2026-12-08 架构巡检轮定案）
- LLM 评审 schema：非整数分一律拒收（`parseReview` FormatException→重试），评审 JSON 用 jsonEncode 存库；改任一 LLM prompt 文案必须同步升 `kPromptVersion`（v3 起）——曾升版说好未落，meta 版本戳失真
- key 从不硬编码：SharedPreferences `siliconflow_api_key`，设置页自填

## Agent skills

### Issue tracker

Issues 在 GitHub Issues（chenxuhl/yanxu，gh CLI）。见 `docs/agents/issue-tracker.md`。

### Domain docs

单上下文：根 `GLOSSARY.md` + `docs/adr/`。见 `docs/agents/domain.md`。
