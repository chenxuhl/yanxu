# 摩擦点推演：从代码列出一次练习的可疑摩擦（wayfinder #24）

- 日期：2026-12-13
- 方法：**只读代码推演**（`lib/pages/` 全部 12 页 + `lib/router.dart` + `lib/services/` + `lib/data/`），不跑 app（本机无 Flutter SDK）。每条结论回溯到源码行号。
- 用途：每条是一个**假设**，待 #25 HITL 口述走查逐条确认或否认。本文不做判断、不给修法。
- 术语以 `GLOSSARY.md` 为准；代码命名与 GLOSSARY 冲突处在文末单独标注，未改任何代码。
- 规模背景：题库 99 题（时事观点 30 / 人生哲思 25 / 职场成长 24 / 面试模拟 20），全部带 `primaryDim` 标签；跟读素材 126 篇（`assets/topics.json`、`assets/materials.json`）。

## 一、主路径步数

主路径（已有画像、处方选到即兴题）：首页（跟读 tab）→ 点处方卡「开始练习」→ 会话页练前准备单 → 点 mic 录音 → 倒计时归零自动停 → 转写/评审 → done → 返回手势离开。**最少交互 = 2 次点击 + 倒计时自动停 + 一次返回手势**。

- **1.1 可能摩擦：冷启动用户的主路径多一层「自选」决策**，因为处方 coldStart 时按钮文案是「开始第一次挑战」但跳的是 `/topics` 话题列表而不是会话页，用户要自己在 99 题里选第一题（`lib/pages/home_page.dart:160-167`、`lib/pages/home_page.dart:278`；`lib/services/prescription.dart:126-141` coldStart 分支；列表点击 `lib/pages/topics_page.dart:205-206`）。冷启动路径最少 3 次点击，且第一次使用即面对选题决策。
- **1.2 可能摩擦：处方卡挂在「跟读」tab 的首页，而即兴挑战另有 tab**，因为底部导航三 tab 是 跟读/即兴挑战/画像（`lib/main.dart:215-218`、`lib/main.dart:248-258`），但「今日处方」卡是跟读 tab 首页 ListView 第一张卡（`lib/pages/home_page.dart:63-67`），处方多数时候出的是即兴题——「想练即兴」的语义入口（tab 1）与实际主入口（tab 0 顶部卡）分居两处。
- **1.3 可能摩擦：排练路径在开录前强制一次文字输入**，因为「我有事要讲」卡先进 `/rehearsal` 输入页，场合一句话必填（空/超 60 字报错）、限时三选一（默认 2 分钟），点「开始排练」才进会话页（`lib/pages/home_page.dart:96`、`lib/pages/rehearsal_page.dart:26-40`、`lib/pages/rehearsal_page.dart:108-114`）。排练主路径 = 3 次点击 + 一次文字输入。
- **1.4 可能摩擦：排练「同一条线」的复用靠标题逐字相同**，因为同标题即复用同题、改一个字就新建一条排练线，且页面没有「过往排练线」列表提示（`lib/pages/rehearsal_page.dart:48-62` 只查 `title == title`；排练题被话题列表排除 `lib/pages/topics_page.dart:72-76`）。
- **1.5 可能摩擦：跟读路径的收尾引导是一个 4 秒即逝的 SnackBar action**，因为跟读录音停止后只弹「已保存，打卡 +1」带「去即兴挑战」action 按钮，无持久入口（`lib/pages/reader_page.dart:184-196`）。
- **1.6 可能摩擦：吐字测评结果只在跟读页存活期间可见**，因为 `_articulate` 后台转写完成后，若用户已离开页面则 `if (!mounted) return` 直接吞掉结果 SnackBar，分数只留在库里（`lib/pages/reader_page.dart:247-268`、静默失败 `lib/pages/reader_page.dart:280-282`）。
- **1.7 可能摩擦：练前准备单一屏信息密度高**，因为正常 idle 整屏是准备单：题面 + 切入角度 + 思路卡入口 + 结构模板 chips + 本次重点 + 预告计时器 + mic（`lib/pages/topic_session_page.dart:789-946`），内容多于一屏时上部可滚而 mic 恒贴底——录音前要消化的前置信息不少。
- **1.8 可能摩擦：4/3/2 重复讲中途没有「终止整套」入口**，因为非末轮停止后 3 秒缓冲即自动开下一轮（`lib/pages/topic_session_page.dart:273-282`），想中途退出只能走录音丢弃弹窗离开整个会话页，已完成轮次已入库、当前轮丢弃（`lib/pages/topic_session_page.dart:257-271` 每轮 stop 即 `addAttempt`）。
- **1.9 可能摩擦：跟读页录完想立刻回听要跳两步**，因为跟读页本身没有本段录音的回放控件，要进 AppBar 历史图标 → 录音历史页再点播放（`lib/pages/reader_page.dart:339-343`；回放只在历史页 `lib/pages/history_page.dart:48-58`）——与即兴会话页等待期自带「回放本段录音」不一致（`lib/pages/topic_session_page.dart:686-699`）。

## 二、等待态清单

- **2.1 可能摩擦：转写+评审总等待最坏约 2 分钟，期间唯一可做的事是回放自己的录音**，因为转写请求超时 60 秒、评审请求超时 60 秒（`lib/services/siliconflow.dart:239`、`lib/services/siliconflow.dart:295`），会话页 saving/transcribing/reviewing 只显示 spinner + 阶段文案 + 回放按钮，无其他可做的事（`lib/pages/topic_session_page.dart:680-704`）。
- **2.2 可能摩擦：等待期间用户被锁在页面里**，因为 busy（saving/transcribing/reviewing）态 `canPop: false` 拦住系统返回与手势，只弹 SnackBar「转写评审中，别走开，马上好」（`lib/pages/topic_session_page.dart:472-484`）；没有「后台等/完成再叫我」选项。
- **2.3 可能摩擦：转写失败文案把网络故障误报成「没录到声音」**，因为空转写与网络异常都映射为 `failedAt: transcribing`（空转写 `lib/services/attempt_pipeline.dart:99-101`；异常 catch `lib/services/attempt_pipeline.dart:122-123`），页面文案统一为「转写失败（可能没录到声音），返回重录」（`lib/pages/topic_session_page.dart:346-350`）——断网用户会被引导去重录而非检查网络。
- **2.4 可能摩擦：key 缺失在一轮录音之后才被发现**，因为录音、时长、入库都不需要 key，直到管线 `run` 才检查 `apiKey()` 为空（`lib/services/attempt_pipeline.dart:87-89`），会话页先转一屏 spinner 再进 failed 态「未配置 API key，本次录音已保存」（`lib/pages/topic_session_page.dart:317-323`、`lib/pages/topic_session_page.dart:1111`）；准备单阶段只有点「思路卡」才会在事前暴露 key 缺失（`lib/pages/topic_session_page.dart:151-155`）。
- **2.5 可能摩擦：key 补救路径要 4 步以上**，因为 failed 态「去设置」→ 填 key → 保存 → 返回会话页 → 点「重试」，5 个动作分处两页（`lib/pages/topic_session_page.dart:1119-1125`；保存并失效管线 `lib/pages/settings_page.dart:33-44`）。
- **2.6 可能摩擦：首页第一张卡冷启动先转圈**，因为处方卡依赖画像/题库/全部 attempts（due 计算），loading 态是一个 20×20 spinner 卡（`lib/pages/home_page.dart:140-148`；`lib/data/providers.dart:204-217` 处方要 `db.allAttempts()` 全表）。
- **2.7 可能摩擦：思路卡首次生成要等 LLM 最长 60 秒**，因为无缓存时同步调 `SiliconFlowIdeas.generate`（超时 `lib/services/siliconflow.dart:399`），按钮变 spinner「生成思路中…」（`lib/pages/topic_session_page.dart:126-180`、`lib/pages/topic_session_page.dart:966-972`）；期间 mic 可按、不阻塞录音。
- **2.8 可能摩擦：空转写被拒评后反馈只有一条 toast**，因为转写 trim 为空直接返回失败（`lib/services/attempt_pipeline.dart:99-101`），attempt 行已入库但无 transcript/review，会话页 failed 态可重试、离开后靠话题历史页「补转写并评审」（`lib/pages/topic_history_page.dart:197`）。
- **2.9 可能摩擦：弱点画像（短板）聚类失败静默回退**，因为 `weaknessProfileProvider` 的 LLM 聚类失败时 catch 后返回旧缓存或 null，用户不会知道画像未更新（`lib/data/providers.dart:251-279`，catch `lib/data/providers.dart:273-278`）；聚类本身在后台跑、不阻塞练习。
- **2.10 可能摩擦：busy 等待期回放录音会与评审出炉的通知撞车**，因为等待期「回放本段录音」走全 app 唯一声源（`lib/pages/topic_session_page.dart:691-696`），评审出炉时触震动 + done 态整屏切换（`lib/pages/topic_session_page.dart:333-339`），正在戴耳机听自己录音的用户会被突然打断。
- **2.11 可能摩擦：跟读吐字测评零等待 UI 也零失败提示**，因为 `_articulate` 是 `unawaited` 后台任务，成功弹 SnackBar、失败/无 key 全静默（`lib/pages/reader_page.dart:181`、catch `lib/pages/reader_page.dart:280-282`）——用户不知道有测评在跑、也不知道没跑成。

## 三、决策点

- **3.1 可能摩擦：练板块有默认（无负担）但首页改不了板块**，因为处方自动按最低分角选题（`lib/services/prescription.dart:107-116`），首页只能「换一题」（同角换题）不能换角（`lib/pages/home_page.dart:283-290`）；指定板块的入口在画像页「练这个」（`lib/pages/profile_page.dart:240-262`）。
- **3.2 可能摩擦：「换一题」的游标不持久化**，因为 skip 只存在内存 StateProvider，重进 app 回到第 0 道候选题（`lib/data/providers.dart:194`；`lib/services/prescription.dart:86` `_pick(pool, seed, skip)`）。
- **3.3 可能摩擦：冷启动/自选路径的选题没有默认**，因为话题列表 99 题平铺、无推荐位，只有筛选 chips 和搜索框（`lib/pages/topics_page.dart:102-131`、列表 `lib/pages/topics_page.dart:205-206`）；搜索框 hintText 自己承认这条路径的摩擦——「重练某道题不用翻列表」（`lib/pages/topics_page.dart:107`）。
- **3.4 可能摩擦：练前目标（结构模板）无默认、不记忆、再讲时还被清空**，因为模板 chips 默认无选中、提示「选一个结构，评审会对照检查」（`lib/pages/topic_session_page.dart:858-874`），选择只存内存；done 态「带着目标再讲」重置 `_template = null` 后直接开录（`lib/pages/topic_session_page.dart:1203`）。
- **3.5 可能摩擦：排练入口两个决策点只有一个有默认**，因为场合一句话必填无默认（`lib/pages/rehearsal_page.dart:38-40`），限时三选一默认 2 分钟（`lib/pages/rehearsal_page.dart:26-28`）。
- **3.6 可能摩擦：done 态同时摆出 4 个行动方向**，因为按钮区并列「带着目标再讲/再练一次」「追问一轮」「查看历史」，下方还有「接下来 · 按你的画像」处方卡（`lib/pages/topic_session_page.dart:1187-1227`、`lib/pages/topic_session_page.dart:1234-1331`）——练完的决策负担集中在一屏。
- **3.7 可能摩擦：准备单「本次重点」只显示短板第一条且不可换**，因为固定取 `weaknesses.first` 渲染（`lib/pages/topic_session_page.dart:893`），用户无法选择本次对照哪条短板。
- **3.8 跟读页两个调节项有持久化默认**（字号 22px、速度 0.62≈正常读速，`lib/pages/reader_page.dart:67-68`、恢复 `lib/pages/reader_page.dart:103-112`）——推测无摩擦，列为对照项。

## 四、回退路径

- **4.1 可能摩擦：录音中退出只有「丢弃」没有「保存已有部分」**，因为确认弹窗只有「继续录音 / 丢弃并离开」两项（`lib/widgets/circle_button.dart:56-77`；会话页 `lib/pages/topic_session_page.dart:486-494`、跟读页 `lib/pages/reader_page.dart:310-320`），而入库门槛是即兴 ≥30 秒、追问 ≥20 秒、跟读 ≥10 秒（`lib/pages/topic_session_page.dart:243-252`、`lib/pages/reader_page.dart:39` + `:175-200`）——录了 29 秒退出=全部丢弃。
- **4.2 可能摩擦：不足最短时长的录音被静默丢弃且只弹一条 toast**，因为即兴 <30 秒直接 `discard()` 回 idle 态、提示「不足 30 秒，未保存」（`lib/pages/topic_session_page.dart:243-253`）——录音内容没有任何留存，需要重录。
- **4.3 可能摩擦：评审中退出无路可走（只能等或杀 app）**，因为 busy 态 `canPop: false` 且没有「稍后补跑」引导（`lib/pages/topic_session_page.dart:472-484`）；杀 app 后 attempt 已入库无 review，补跑入口在话题历史页（`lib/pages/topic_history_page.dart:197-200`），但会话页离开路径上没有指过去。
- **4.4 可能摩擦：done 态不点任何按钮直接离开是安全的，但「下次目标」下次看不见**，因为录音/转写/评审均已入库、画像进度已级联刷新（`lib/pages/topic_session_page.dart:330-338`、失效点 `lib/data/providers.dart:141-145`），而准备单只显示短板第一条，不显示上次评审的 focus 目标（`lib/pages/topic_session_page.dart:858-895`）——「带着目标再讲」的快捷入口只存在于 done 态那一屏（`lib/pages/topic_session_page.dart:1172-1210`）。
- **4.5 可能摩擦：failed 态离开后，重试入口变深**，因为会话页 failed 态有「重试」按钮（`lib/pages/topic_session_page.dart:1126-1130`），离开后补跑要去话题历史页点「补转写并评审/补评审」（`lib/pages/topic_history_page.dart:197-200`）——两级页面 + 一条 hint 之外无引导。
- **4.6 可能摩擦：录音中杀 app 会留下不入库的孤儿文件**，因为 `addAttempt` 只在 `_stop` 成功路径上执行（`lib/pages/topic_session_page.dart:257-260`），录音中进程死亡时音频文件已写入文档目录但无库行指向它（`lib/pages/topic_session_page.dart:182-208` start 时即落盘路径）。
- **4.7 可能摩擦：stop 失败（录音器异常）时反馈与实际去向可能不符**，因为即兴走 `StopFailPolicy.keep`、提示「已尽量保留录音」（`lib/data/recording_session.dart:17-21`、`lib/pages/topic_session_page.dart:236-239`），但该文件是否真的能播无验证，历史页播放时才可能发现文件损坏（「播放失败」`lib/data/recording_list.dart:95-99`）。
- **4.8 对照：跟读完成态退出零风险**，因为跟读 stop 即同步入库（≥10 秒），无评审等待（`lib/pages/reader_page.dart:172-184`）——回退路径上跟读最安全。

## 五、状态残留

- **5.1 可能摩擦：全部录音 → 素材历史页是死端**，因为历史页只有录音行（播放/分享/删除），没有「回该素材跟读页」入口（`lib/pages/history_page.dart:39-58`；跳转来源 `lib/pages/recordings_page.dart:144`）——想继续练同一素材得退出去首页/跟读 tab 再找卡。
- **5.2 画像页「练这个」的上下文是连续的**，因为 forceDim 被处方尊重、直接 push 会话页/跟读页（`lib/pages/profile_page.dart:240-262`；`lib/services/prescription.dart:119-121`）——列为对照项（推测无摩擦）。
- **5.3 可能摩擦：话题历史页没有「再讲一遍」入口**，因为历史页行只有播放与补跑（`lib/pages/topic_history_page.dart:183-202`），重练同题要退回话题列表搜索（`lib/pages/topics_page.dart:107`）或从首页处方再被推荐到。
- **5.4 可能摩擦：「待转写」徽标不可点、要点进去才见补跑**，因为挑战录音库行上的「待转写」徽标是纯展示，行点击进话题历史页后才有「补转写并评审」按钮（`lib/pages/attempt_library_page.dart:353-357`、`lib/pages/topic_history_page.dart:197`）。
- **5.5 tab 与缓存的状态连续**：三 tab 保活滚动位置（`lib/main.dart:212-218`）、处方 skip 内存存活（`lib/data/providers.dart:194`）——列为对照项。
- **5.6 思路卡按题缓存跨会话连续**，因为缓存键 `ideas_<topicId>` 存 prefs，同题重练不重新生成（`lib/pages/topic_session_page.dart:126-180`）——列为对照项。
- **5.7 可能摩擦：过往排练线无列表入口**，因为排练题不进话题列表（`lib/pages/topics_page.dart:72-76`），同场合排练要重新输入一模一样的标题才能回到同一条线（`lib/pages/rehearsal_page.dart:48-62`）；过往排练只能从挑战录音库里翻（`lib/pages/attempt_library_page.dart:382` 行点击按 topicId 归组）。
- **5.8 可能摩擦：会话页的历史入口首次练习前不存在**，因为「已练 N 次 · 点击查看本话题挑战记录」卡在 N=0 时隐藏（`lib/pages/topic_session_page.dart:760-778`）——练完第一次退出重进后它才亮，首次会话期内「录音去哪了」无页面内提示。
- **5.9 可能摩擦：从会话页 failed(key) 态去设置页再返回，页面状态仍在但用户可能迷路**，因为 `/settings` 是 push 路由、返回后会话页保持 failed 态（`lib/pages/topic_session_page.dart:1119-1125` push 而非 replace），路径本身连续——需要真机确认的是多页跳转后用户是否还记得回来点「重试」。

## 术语冲突标注（代码名 vs GLOSSARY，只标不改）

- `lib/pages/reader_page.dart:185`「已保存，打卡 +1」使用「打卡」一词；GLOSSARY「进度卡」条目口径为「练习连续非打卡」，_Avoid_ 含「连续打卡」。UI 文案与词汇纪律存在残留。
- `lib/services/weakness_profile.dart`（及 `weaknessProfileProvider`，`lib/data/providers.dart:251`）沿用「弱点画像」命名；GLOSSARY「短板」条目 _Avoid_ 明确列出「弱点画像」。代码标识符未改，页面 UI 上显示的是「你的短板」（`lib/pages/profile_page.dart:335`）。

## 推演无法覆盖的（需要真实使用 / 口述走查 #25）

- 「今日处方」「练前重点」「切入角度」「带着目标再讲」这些词用户是否第一眼读懂（术语自解释性只能口述验证）。
- 最后 10 秒倒计时红色放大 + 1.3x 缩放的压迫感，是助力收尾还是引发紧张（`lib/pages/topic_session_page.dart:707-737` 的设计意图无法从代码判断实际体感）。
- 转写+评审 1~2 分钟等待中用户的真实耐心、离屏率，以及「别走开，马上好」SnackBar 是否起到安抚作用。
- 用户会主动点「结束」还是等倒计时归零自动停——两种停止行为比例影响对自动停设计的评价。
- 「脑袋空空？看思路」文案的触发率与是否存在羞耻感门槛（收起式设计是否如预期防照念）。
- 结构模板四个名字（PREP / 正反合 / 时间轴 / STAR）的用户认知度，未选中时的解释文案是否够用。
- 排练输入场合时，用户是否记得上次的标题逐字（决定「同场合复用」机制实际能否命中）。
- busy 拦返回被锁在页面内的情绪代价（硬件返回无响应 + toast 是否被理解为故障）。
- SnackBar action（「去即兴挑战」「拿去讲即兴题」）4 秒窗口内的错过率（`lib/pages/reader_page.dart:188-193`、`lib/pages/reader_page.dart:258-266`）。
- 跟读默认滚速 0.62（≈正常读速）与 22px 字号对真实用户的合适度（`lib/pages/reader_page.dart:67-68`）。
- 4/3/2 重复讲「歇 3 秒自动开下一轮」的节奏体感（间隔是否太短/被动感）。
- 冷启动「先完成一次即兴挑战」引导是否被理解为一个必经步骤（`lib/pages/home_page.dart:238-243`、`lib/pages/profile_page.dart:41-56`）。
