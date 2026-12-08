# LESSONS — 教训台账

> 只追加不改历史；重复 3 次的教训提议升级为硬规则（写入 AGENTS.md/CLAUDE.md 或 rules 结构，条目状态改「已升级」）。项目暂无 AGENTS.md/CLAUDE.md 与 rules/ 结构，条目停在「提醒中」。

### 2026-11-17｜本机无 Flutter SDK，构建/analyze/UI 验证只能在构建机做
- 触发：改 db 层要跑 drift codegen 和测试，本机找不到 flutter/dart，找了一圈确认没装
- 根因：Flutter SDK 只在构建机上，本机是纯编辑环境，但按惯性先试了 flutter 命令
- 规矩：本机用纯 Dart harness（stub 掉 path_provider、换 riverpod import）跑 drift build_runner 与数据层测试，产物拷回仓库，绝不手写 db.g.dart
- 状态：已解除（2026-11-17 已在本机安装 C:lutter 并入 PATH，直接 flutter 命令）

### 2026-11-17｜SDK/大文件下载先走 storage.flutter-io.cn 镜像
- 触发：googleapis 直连下 Dart SDK 只有 ~100KB/s，600s 前台超时被迫转后台还没下完
- 根因：默认用官方源，没先想国内镜像
- 规矩：Dart/Flutter 相关下载直接用 storage.flutter-io.cn 等镜像源，别直连 googleapis
- 状态：提醒中

### 2026-11-17｜drift 迁移测试必须用原生 sqlite3 造旧库
- 触发：迁移测试用 AppDb(NativeDatabase(空文件)) 造 v1 库，drift 对空库直接走 onCreate 建出 v2 全部表，测试里的 CREATE TABLE 撞车报「table already exists」
- 根因：不知道 drift 对空文件的建库路径绕不开迁移分支，用 drift 自己造旧库是死路
- 规矩：模拟旧版本库一律用 sqlite3 原生 API 手建表 + 设 PRAGMA user_version，再用新版 AppDb 打开触发 onUpgrade
- 状态：提醒中

### 2026-11-17｜drift 的 DateTime 按秒存
- 触发：recordOpen 测试同秒两次写入，断言 lastOpenedAt isAfter 翻车（Expected true, Actual false）
- 根因：drift 默认把 DateTime 存成秒级 epoch，同秒写入分不出先后
- 规矩：比较 drift 时间戳先后用 isBefore == false 这类不敏感于秒内精度的断言，或插入时显式错开秒
- 状态：提醒中

### 2026-11-17｜发版脚本 release.py 用了 Windows 的 copy 命令
- 触发：盘点发版流程时发现 tools/release.py:16 用 `copy`，构建机（Linux）上必挂
- 根因：脚本按 Windows 环境写的，且该脚本还没在任何机器上真跑通过
- 规矩：下次发版前先把 copy 改成 cp，并确认 pubspec 版本号已 bump
- 状态：已解除（现役环境即 Windows，copy 可用；若迁 Linux 构建机时再翻回）

### 2026-11-18｜PowerShell 文本管道会毁坏中文文件（重复 2 次）
- 触发：`Get-Content | -replace | Set-Content` 改 .dart/.md，产出「合法 UTF-8 但内容是 GBK 乱码」，flutter 仍能编过
- 根因：PS 5.1 管道对无 BOM UTF-8 按 ANSI 读写，重编码无声丢失
- 规矩：中文文件的批量改动一律用 python 脚本或 Edit 工具，PS 管道只用于纯 ASCII；已装 pre-commit UTF-8/BOM 检查（tools/check_utf8.py）兜底
- 状态：已升级（pre-commit 强制检查）

### 2026-12-07｜Edit 工具改多层括号行，凭记忆重构 3 次失配
- 触发：reader_page snackbar 加 mounted 防护，箭头函数多层闭括号（SnackBarAction+SnackBar+showSnackBar），oldText 连续 3 次括号数错
- 根因：没看原文就重构，闭括号层数靠脑补；且前一轮「成功」提示实际只改了同调用里的另一个文件，误以为已改
- 规矩：改含多层闭括号/长链调用的行，先 `sed -n 'X,Yp' file` 看原文照抄 oldText；改完立刻 `flutter analyze` 秒验，不等全量 test
- 状态：提醒中

### 2026-12-08｜多块 edit 前先读目标区域原文，尤其上一轮自己刚改过的段
- 触发：架构轮 4 次编辑翻车——6 块 edit 因 appBar 块缩进不匹配整批原子回滚、历史页 .run 括号错位（pre-commit analyze 门拦下）、.then((p) => p.basename) 变量遮蔽、一次 oldText=newText 空编辑
- 根因：改的是本会话早期自己写过的区域，缩进/结构已不在工作记忆里，凭印象构造 oldText；大批编辑一次发，一块不匹配整批作废
- 规矩：多块 edit 前先 read 目标区域精确原文（sed -n 或 read 定位行号），对最近编辑过的段落尤其如此；大批编辑分批发，每批 ≤3 块；闭包变量名避开包别名（p/s/d）
- 状态：提醒中
