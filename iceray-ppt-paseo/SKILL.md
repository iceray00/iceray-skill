---
name: iceray-ppt-paseo
description: >-
  用 paseo 编排的三模型协同做 PPT 工作流（通用场景：汇报、答辩、大作业、论文精读、技术方案、调研路演等）。
  Neon（antigravity/gemini-4-neon high）当主驾：通读资料、说人话写作、核验依据、按需写配套脚本/工具、选定视觉底子与素材并做出内容完整的初版 PPT（v1）；
  DeepSeek（claude/deepseek-flash max）当极速审稿员与补洞手：速度飞快且极便宜，负责交叉审阅、补充盲区、事实核查与低成本预检/终检；
  Fable 5.2（claude/Claude Fable 5.2 high）价格极贵，严格只在最后一公里出场，发挥顶级审美对初版 PPT 做视觉精修（Refine），绝不从头做 PPT。
  当用户需要做高质量 PPT、或输入 /iceray-ppt-paseo、或提到“Neon 做初版 + DeepSeek 审查 + Fable 精修 PPT”时使用。
user-invocable: true
argument-hint: "[--tier 1|2|3] [--auto-fable] [--minutes <时长>] <主题、要求或资料路径>"
---

# iceray-ppt-paseo：Neon + DeepSeek + Fable 通用三模型做 PPT 工作流

用对三个模型各自最强的能力，做出**内容扎实、说人话、有据可依、审美顶级**的 PPT，同时**死死控住最贵模型 Fable 5.2 的调用与上下文成本**。

**User's request:** $ARGUMENTS

本 skill 目录记作 `$SK`（加载本文件时给出的所在目录；经 `install.sh --agents` 安装在 `~/.claude/skills/iceray-ppt-paseo` 和 `~/.agents/skills/iceray-ppt-paseo`）。执行命令时把 `$SK` 替换为实际绝对路径。

---

## 1. Prerequisites

读 **paseo** skill（agent、workspace、CLI 语义以它为准）。即使未装 paseo skill 也能继续：本流程所有派工与守候都封装在 `$SK/scripts/` 中。

三模型固定角色与默认启动配置：

| 角色 | 派工参数 | Paseo 配置 | 核心特长 | 负责什么 | 严禁做什么 |
|---|---|---|---|---|---|
| **主驾 / 写手**：Neon | `neon` | `antigravity` / `gemini-4-neon`<br>thinking `high`，mode `full-access` | 说人话、量大管饱、长文本消化强、写作与结构化叙事极佳、性价比高 | **默认当前主会话**；通读资料、定角度与故事线、终审证据、按需写配套小工具/数据分析脚本、选定合适视觉底子与圈注配图、写讲稿、**产出内容 100% 完整的初版 PPT (`v1`)**、打包瘦身交接包、验收终稿 | 不把未定稿或有低级错误的草稿直接扔给 Fable |
| **速审员 / 补洞手**：DeepSeek | `deepseek` | `claude` / `deepseek-flash`<br>thinking `max`，mode `bypassPermissions` | **速度飞快、极便宜**、适合多角度挑刺、并行补洞、机械核对 | 独立复读原始资料补盲区、逐条核查事实与逻辑漏洞、快速整理/抽取数据、**送 Fable 前给 PPT v1 做低成本预检**、Fable 交卷后做终版事实与页码核对 | 不负责高阶视觉审美重设计 |
| **美术总监**：Fable 5.2 | `fable` | `claude` / `Claude Fable 5.2`<br>thinking `high`，mode `bypassPermissions` | **审美天花板**（版式节奏、信息层级、学术/专业配色、克制留白、信息图与视觉叙事） | **仅在最后一公里出场**：对内容已完全锁定的初版 PPT (`v1`) 做**单轮视觉审美精修（Refine）**，把 70 分初版抬到 95+ 分 | **绝不从头做 PPT**；绝不读大批原始 PDF/文档；绝不做调研、写初稿、写业务代码；绝不为改错别字或调数字被再次唤醒 |

> 如果当前主会话不是 Neon（例如用户在 Fable 会话里触发本 skill），先提醒用户一次「本流程推荐用 Neon 当主驾最省钱」，再把重活经 `dispatch.sh ... neon` 派给 Neon，避免昂贵模型长期空转。

---

## 2. Fable 5.2 省钱五条铁律（Hard Guardrails）

Fable 5.2 与 Neon / DeepSeek **不在同一价格数量级**，以下规则为硬性红线：

1. **绝不从头做 PPT，内容不锁不请 Fable**：必须等大纲与论据锁定、DeepSeek 交叉审阅与 v1 预检全部通过、配图素材与视觉方向就位、错别字与明显排版溢出已由 Neon 清干净后，才进入 Phase 4。
2. **极简投喂（Context Diet）**：召唤 Fable 前，Neon 必须把所需内容精简打包到 `.iceray-ppt/fable_handoff/`（规范见 `$SK/references/fable-cost-guardrails.md`）：只放 v1 PPT 源码/脚本、v1 每页 PNG 渲染图、实际用到的配图素材（以及可选的模板/角标 Logo 文件）、以及 ≤150 行的 `HANDOFF.md`。**严禁**让 Fable 读取大体积原始 PDF、全量资料库或过程草稿。
3. **分档控制成本，动用前先确认**（除非用户显式传了 `--auto-fable`）：进入 Phase 4 前向用户简报交接包内容与推荐档位，确认后再派工：
   - **Tier 1（极省钱·样板间模式）**：Fable 只定整套视觉设计规范 + 改造母版 + 精修 **2~3 张最核心标杆页**（如封面、核心架构/方法页、重磅数据/证据对比页）；剩余常规页由 **Neon 严格沿用标杆页样式批量统一**。
   - **Tier 2（标准·全套单轮精修，默认）**：Fable 在 1 轮内完成整套 `v1` PPT 的全局审美升级 + 渲染自检 1 次即收工（最适合 6~15 页关键汇报）。
   - **Tier 3（超低成本·纯视觉诊断）**：Fable 只看 `v1` 的渲染 PNG 预览图，输出逐页精确的视觉问题诊断与代码级修改参数，由 **Neon 执行修改**。
4. **默认单次调用（Single-Pass）**：Fable 交付后，文字笔误、微调数字、增补页码、润色讲稿一律由 **Neon / DeepSeek 自己动手**，**禁止为小修小补再次唤醒 Fable**。
5. **返工上限 1 次且需用户批准**：仅当终版存在明显视觉硬伤时，才允许向用户说明具体问题并获批准后，向 Fable 发起最多 1 次定点返工。所有 Fable 调用由脚本自动登记进 `.iceray-ppt/fable_usage.log` 与账本。

---

## 3. 参数解析

1. `--tier 1|2|3`：指定 Fable 精修档位（未传时在 Phase 0 结合页数与场景推荐：6~15 页核心 Pre 默认 Tier 2；>15 页或预算敏感推荐 Tier 1；轻量内部汇报推荐 Tier 3）。
2. `--auto-fable`：允许 Phase 4 在满足锁稿条件后直接派给 Fable，无需停下来二次确认（仍严格执行 Context Diet 与单轮上限）。
3. `--minutes <时长>`：目标展示时长（如 `--minutes 5` 对应约 6~9 页、800~950 字口语讲稿；未传则从材料推断或向用户确认）。
4. 其余文本：PPT 主题、汇报要求、资料目录或说明文档路径。

---

## 4. 压缩或重启后的恢复协议

若上下文被压缩或 Paseo 重启，只要工作目录存在 `.iceray-ppt/` 或存在 `ip=worker` 标签的 agent，在做任何新操作前先执行：

1. 完整重读本文件（`$SK/SKILL.md`，路径也记在账本开头）。
2. 读取 `.iceray-ppt/ledger.md`、`.iceray-ppt/plan.md`、`.iceray-ppt/fable_usage.log`。
3. 运行 `paseo ls --label ip=worker` 与账本逐项对账，核实 `in_progress` 任务的实际状态。
4. 对仍在运行但后台守候已断的工人，重新挂 `watch-bg.sh`（Antigravity）或 `watch.sh`（Claude Code）。

---

## 5. 自适应六阶段工作流

本流程适用于**任何做 PPT 的场景**（学术汇报、课程大作业、论文精读、技术架构评审、调研报告、项目答辩、产品路演等）。根据任务是否有外部资料、是否需要配套代码/Demo，灵活裁剪对应子步骤，但**核心节奏不变：Neon 吃透写初版 → DeepSeek 极速审稿补洞与预检 → Fable 压轴视觉精修 → Neon/DeepSeek 低成本终验**。

### Phase 0：建档定盘（Neon 主导）

1. 在目标项目/工作目录初始化工作区与环境预检：
   ```bash
   bash "$SK/scripts/init.sh" "<工作根目录>"
   ```
   检查输出中的三模型可用性与本地 PPT/PDF 渲染工具链（`python-pptx`、`Pillow`、`pdftoppm`、`libreoffice` 等）；有 `[FAIL]` 就先报告用户。
2. 阅读用户的需求说明与已有材料目录，写 `.iceray-ppt/plan.md` 并初始化 `.iceray-ppt/ledger.md`，明确：
   - **汇报场景与受众**：学术答辩 / 课程 Pre / 组会 / 技术评审 / 商务路演；
   - **核心视角与时长**：展示几分钟、目标页数、需紧扣什么核心角度；
   - **是否含附加产出**：是否同时需要书面报告、数据分析脚本或配套小工具/Demo；
   - **视觉风格与角标 Logo 确认（不锁死固定模板！）**：
     - **主动问作者一句**：「需不需要展示学校/机构 Logo（如清华 Logo 等）？」
     - 若**不需要** → 直接放手设计，由 AI 根据本次主题自由挑选最好看的底子与风格（例如纯白极简底、偏淡黄/暖米纸底、浅灰极简底、或定制学术/杂志/科技风，**绝不锁死单一模板**）；
     - 若**需要** → 也不必硬套死板厚重的整套官方模板，可以直接在好看的自定义底子上，把 Logo 克制地放在页面一角（如封面 + 内页角落小角标）；只有作者明确提供了指定 `.pptx` 模板文件时才强套该模板；
   - **Fable 精修档位**：Tier 1 / 2 / 3。
3. 影响整体方向的边界问题**一次性集中向用户确认**（≤4 个清晰选项），避免中途反复打断。

---

### Phase 1：资料深读、选题定调与论据初稿（Neon 主导）

- **谁干**：Neon 自己干（若面对十几篇长 PDF 或大批量原始文档需要快速摸底，可先并行派 1~3 个 `deepseek` 速读切片输出索引，再由 Neon 统筹综合）。
- **做什么**：
  1. 消化原始资料（论文、报告、代码库、实验数据或主题调研），筛选最有力度的切入角度与主线叙事；
  2. 输出：
     - `.iceray-ppt/draft_storyline.md`（说人话的故事线、每部分核心观点与逻辑递进）；
     - `.iceray-ppt/evidence.md`（按 `$SK/templates/evidence-matrix.md` 登记关键论据：精确来源文件/页码/图号/原始数据/结论边界）。
  3. 严守客观准确：没有一手依据的推断标明 `[待核验]`，绝不编造数据或夸大结论。

---

### Phase 2：极速交叉审阅与补洞（派 DeepSeek，可并行）

- **谁干**：经 `dispatch.sh` 派 `deepseek` 工人（`claude/deepseek-flash`, thinking `max`）。因为便宜且速度飞快，复杂题材可拆成 1~2 路并行（例如：一路做「事实核查与反驳挑刺」，一路做「盲区深挖与补充论据」）。
- **怎么做**：
  1. 复制 `$SK/templates/deepseek-audit-brief.md` 到 `.iceray-ppt/briefs/T2-audit.md` 并填满（源材料路径、Neon 的初稿与证据表路径、审查要求、输出路径）。
  2. 派工并挂后台守候（见 §6）。
- **验收标准**：DeepSeek 必须交付带明确出处的：
  - **挑刺清单**：证据不牢、数字/页码有出入、逻辑断层、存在反例或替代解释的条目；
  - **补洞清单**：原资料中被 Neon 遗漏的高价值角度、数据对比或关键案例；
  - **保留建议**：逐条标注 `铁证保留` / `需补充佐证` / `建议剔除`。

---

### Phase 3：终审锁稿 + 可选配套产出 + PPT 初版 `v1` + 预检（Neon 主导，DeepSeek 预检）

目标是把内容、证据、素材与逻辑打磨到 **100% 锁稿状态**，让初版 PPT (`v1`) 达到**内容 100 分、叙事 100 分、基础排版 65~75 分**。

1. **证据终审与锁稿（Neon）**：
   - 亲自对照原始资料复核 DeepSeek 的每条质疑与补充（不盲信二手结论）；
   - 形成最终锁定版 `.iceray-ppt/evidence_locked.md` 与定稿大纲 `.iceray-ppt/outline_locked.md`。

2. **可选配套产出（按需，Neon 主导）**：
   - 若本次任务包含配套小工具、实验验证、数据分析脚本或可视化图表，由 Neon 实现并用真实样本跑通测试（坚持客观准确，不造假、不硬编码）；
   - 截取清晰的真实运行结果图/图表，作为 PPT 核心展示素材。

3. **准备视觉底子、配图与设计参考（Neon）**：
   - **视觉底子不锁死**：除非用户明确指定了现成 `.pptx` 模板，否则不要硬套单一高校/官方模板！由 AI 按主题自由选择最合适、好看的底色与版式基调（如纯白极简底、偏淡黄暖米纸底、浅冷灰底、或深浅搭配的出版物风）；若用户在 Phase 0 表示需要展示学校/机构 Logo，仅需准备好透明背景小 Logo，后续克制地放在页面角落即可；
   - 裁切高分辨率原图/截图，并做好清晰的重点圈注（高对比红/强调色方框、局部放大对比、箭头标注）；
   - 如需引入特定 PPT 绘图参考或已有审美 skill（如学术图表去 AI 味规范），提炼最核心的 5~10 条要求放进后续 `HANDOFF.md`（详见 `$SK/references/ppt-pipeline-and-aesthetic.md`）。

4. **制作初版 PPT `v1` + 口语讲稿（Neon）**：
   - 读 `$SK/references/ppt-pipeline-and-aesthetic.md` 选择**代码驱动管线**（优先 `python-pptx` 脚本生成，可直接加载 `.pptx` 模板母版、源码清晰、极方便 Fable 精修；若无需 `.pptx` 模板也可走 HTML/Slidev/Marp）；
   - 严格匹配展示时长与信息密度：说人话、短句化、一页一个核心信息，绝不把整段论文/报告直接贴进幻灯片；
   - 产出 `ppt_v1/build_ppt.py`（或对应源码）、`ppt_v1/slides_v1.pptx`、`ppt_v1/speaker_notes.md`，并导出每页 PNG 预览到 `ppt_v1/previews/`（无 LibreOffice 时参考 `$SK/references/ppt-pipeline-and-aesthetic.md` 的替代检查方案）。

5. **送 Fable 前的低成本预检（派 DeepSeek）**：
   - 派 `deepseek` 速检 `ppt_v1/`：核对数字与引文 100% 忠实于 `evidence_locked.md`、查错别字与标点、核算讲稿时长（约 170~190 字/分钟）、标出单页文字过密或逻辑不顺处；
   - Neon 修复所有预检问题，确认 **Content Freeze（内容锁稿）**。

---

### Phase 4：Fable 5.2 最后一公里审美精修（预算闸门！）

先读 `$SK/references/fable-cost-guardrails.md`，严格按序执行：

1. **组装极简交接包 `.iceray-ppt/fable_handoff/`**：
   - 只放入必需文件：`HANDOFF.md`（≤150 行）、v1 生成源码、实际用到的 `assets/`（若需角标 Logo 或指定模板一并放入）、v1 渲染图 `previews/`；
   - **绝对剔除**原始大 PDF、全量资料与中间草稿。

2. **预算闸门确认**：
   - 若用户未传 `--auto-fable`，先向用户汇报：① 推荐/选定的档位（Tier 1 / 2 / 3）；② 交接包文件清单与总大小；③ 计划让 Fable 重点精修的视觉方向。获确认后再派工。

3. **单次派工给 Fable 5.2**：
   - 复制 `$SK/templates/fable-refine-brief.md` 到 `.iceray-ppt/briefs/T4-fable-refine.md` 并填写（要求输出到 `ppt_final/`，不覆盖 `ppt_v1/` 便于前后对比）；
   - 用 `dispatch.sh` 派给 `fable`（如已有关键页预览图，可附 `--image` 或让 Fable 直接读取交接包里的 `previews/`）：
     ```bash
     id=$(bash "$SK/scripts/dispatch.sh" T4 fable .iceray-ppt/briefs/T4-fable-refine.md --workdir fable-refine)
     ```
   - 立刻记账并挂后台守候。

4. **Tier 1 / Tier 3 衔接（Neon 接棒）**：
   - **Tier 1**：Fable 交付设计系统 + 2~3 张标杆页代码 → **Neon** 严格沿用其色板、字号、栅格与组件，把其余页面全部统一升级到 `ppt_final/`；
   - **Tier 3**：Fable 交付逐页视觉诊断与精确修改参数 → **Neon** 落实全部修改并重渲染。

---

### Phase 5：低成本终验与交付（Neon + DeepSeek）

1. **视觉终验（Neon）**：运行最终脚本生成 `ppt_final/slides_final.pptx` 并导出每页 PNG，逐页检查文字截断、元素重叠、图片比例、模板一致性与可读性。
2. **事实与讲稿终核（DeepSeek 或 Neon）**：确认 Fable 精修未误改锁定数字、未漏掉关键来源标注、页序与 `speaker_notes.md` 完全对齐。
3. **小修小补不扰 Fable**：发现错别字、页码笔误或小坐标偏差，由 **Neon 直接改代码重生成**，严禁再次唤醒 Fable。
4. **归档收尾**：`paseo archive <agent-id>` 归档本次子 agent；向用户提交清晰交付清单（终版 PPT、初版对比路径、演讲稿、锁定论据表、可选配套工具），并附上 `.iceray-ppt/fable_usage.log` 中的 Fable 调用次数记录。

---

## 6. Paseo 派工、守候与防坑规范

### 统一走脚本派工
一律使用 `$SK/scripts/dispatch.sh`（底层 `paseo run --provider ... --model ...`）：
- **禁止用 MCP `create_agent` 开 Claude Code 系子 agent**（规避 Paseo `extraArgs.resume` 导致子 agent 写进主脑会话文件的陷阱）；
- **禁止传 `background: true`**（保证所有子 agent 在 Paseo UI 中可见）。

```bash
# 派 DeepSeek 做审稿 / 补洞 / 预检（便宜飞快，文件不冲突时可并行 2~3 个）
id=$(bash "$SK/scripts/dispatch.sh" T2-audit deepseek .iceray-ppt/briefs/T2-audit.md --workdir ds-audit)

# 派 Fable 5.2 做最后一公里视觉精修（严格遵守 §2 预算闸门）
id=$(bash "$SK/scripts/dispatch.sh" T4-refine fable .iceray-ppt/briefs/T4-fable-refine.md --workdir fable-refine)
```

### 后台守候（等回调，绝不轮询！）
- **主驾为 Antigravity（Neon）时**：禁止用 `nohup ... &` 塞进同一条命令（会导致 agy 工具步卡在 `CORTEX_STEP_STATUS_WAITING`）。必须使用脱离式守候脚本，运行完立即交还控制权等回调：
  ```bash
  bash "$SK/scripts/watch-bg.sh" "$id" ds-audit
  ```
- **主驾为 Claude Code 时**：用 Bash 后台模式运行：
  ```bash
  bash "$SK/scripts/watch.sh" "$id"
  ```
- **返工 / 续发消息**：统一用 `watch.sh <id> --send <消息文件>`（或 `watch-bg.sh <id> <任务名> --send <消息文件>`），不要裸跑 `paseo send` 后立刻 wait。

### 常见异常处理
- **429 / 限流**：`watch.sh` 自动指数退避并催促工人从断点续做；退出码 `4`（重试用尽）再报告用户。
- **流卡死（退出码 `5`）**：脚本已自动 `paseo stop`；先看 `paseo logs <id> --tail 30` 和产物文件，活已干完就直接验收，未干完则发简短续做说明。
- **非限流错误（退出码 `2`）**：看 `paseo logs <id> --tail 20` 和 `paseo inspect <id>`；若报 `SHARED_SESSION`，停止使用该 agent 并用脚本新开。

---

## 7. 工作区目录约定

```text
<工作根目录>/
├── .iceray-ppt/
│   ├── plan.md                 # 目标、时长、交付清单与 Fable 档位
│   ├── ledger.md               # 任务状态、agent id 与 Fable 调用账本（唯一权威）
│   ├── evidence.md             # Phase 1 初步论据表
│   ├── evidence_locked.md      # Phase 3 终审锁定的论据表
│   ├── fable_usage.log         # 每次调用 Fable 的自动审计日志
│   ├── briefs/                 # 派工与返工 brief 原文
│   ├── fable_handoff/          # 给 Fable 的极简交接包（严禁放原始大 PDF）
│   └── workdirs/               # 各子 agent 的独立临时工作目录
├── ppt_v1/                     # Neon 产出的初版 PPT 源码、.pptx、预览图与讲稿
└── ppt_final/                  # Fable 精修后的终版 PPT 源码、.pptx、预览图与终版讲稿
```
