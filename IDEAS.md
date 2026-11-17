# IDEAS — 产品想法池

> 只记录，不实施。想法按时间倒序追加。

## 公网话题即兴阐述训练（暂无名，2026-11-16）

**核心玩法**

1. app 中新增一个板块：从公网挑选**高关注度 topic**（热门话题）
2. 点进 topic → 点「开始」→ 计时 + 录音，要求在 topic 规定的**几分钟之内**完成阐述
3. 录音**转文本**后发给 **DeepSeek** 对阐述内容进行评审，输出评审结果 + 改进意见

**扩展方向**

- topic 分多个类别
- **职场面试类 topic**：引入专业 skill（专业评审体系），结合 AI 一起做评审

**实施前需要澄清的问题**

- 「几分钟」的具体时限，是否按类别区分
- DeepSeek 的接入方式（app 直连还是自建后端）、API key 放哪
- 评审维度怎么定，尤其面试类需要专业评分体系（skill 具体指什么形式）

**topic 源（2026-11-17 方向已定，方案细节待确认）**

用户约束：公网获取、价值高、适合口才锻炼。方案：热榜当原料 + LLM 过滤改写，构建期流水线（复用 tools/build_materials.py 模式）：

1. 抓取：免费热榜聚合接口（如 UAPIS，无需 key，微博/知乎等 40+ 平台）
2. LLM 过滤改写（硅基流动 DeepSeek Flash）：按「价值标准」筛选，改写成「你怎么看 X」式题目并分类
3. 产出 topics.json 打进 assets 或推 repo 供 app 拉取；app 运行时不直连热榜

价值过滤标准：①有观点空间能说 3 分钟 ②普通人有生活经验可谈 ③时事只留观点之争或已冷却话题 ④剔除娱乐八卦/灾难苦难/纯梗。

类别：时事观点（热榜保鲜）；人生哲思、职场成长（LLM 生成常青题）；面试模拟（题库 + LLM 生成：自我介绍、优缺点、情景题、压力题）。

备选：app 直连热榜 + 运行时 LLM 过滤（缺点：第三方接口不稳、烧 key）；自部署 TrendRadar 开源项目做热点监控。

**已定结论**

- **语音转文本（2026-11-17 定）**：用硅基流动 SiliconFlow 云 API，模型 `FunAudioLLM/SenseVoiceSmall`（免费模型档，同列表还有 `TeleAI/TeleSpeechASR` 备选）。接口 `POST https://api.siliconflow.cn/v1/audio/transcriptions`，multipart 传音频（≤1 小时 / ≤50MB），返回 `{"text": ...}`。
  - **PoC 已验证（2026-11-17）**：m4a 可直传（AAC-LC 64kbps，与现有跟读录音同格式，无需改 wav）；~30s 中文测试音频转写准确率约 96%（3 处同音字错），标点自动加；同一 key 调 `deepseek-ai/DeepSeek-V4.1-Flash` 评审链路跑通，四维打分 + 改进建议质量可用。LLM 会把转写错字当学员口误，正式 prompt 需注明「以下为转写稿」。
  - key 不打进 APK：app 设置页由用户自填（连 DeepSeek key 一起，或直接用硅基流动一个 key 同时调 ASR + DeepSeek），存 shared_preferences
  - 转文本抽成小接口 `transcribe(path) → text`，将来要离线/限流卡住时换 sherpa-onnx + SenseVoice 端上实现

