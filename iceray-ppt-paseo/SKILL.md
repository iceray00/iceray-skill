---
name: iceray-ppt-paseo
description: >-
  用 paseo 编排的三模型协同做 PPT 工作流（通用场景：汇报、答辩、大作业、论文精读、技术方案、调研路演等）。
  Neon（antigravity/gemini-4-neon high）当主驾：通读资料、说人话写作、核验依据、按需写配套脚本/工具、选定视觉底子与素材并全力做出可直接上台的高水准初版 PPT（v1）；
  DeepSeek（claude/deepseek-flash max）当极速审稿员与补洞手：速度飞快且极便宜，负责交叉审阅、补充盲区、事实核查与低成本预检/终检；
  Fable 5.2（claude/Claude Fable 5.2 high）价格极贵，严格只在最后一公里出场，发挥顶级审美对初版 PPT 做视觉精修（Refine），绝不从头做 PPT。
  当用户需要做高质量 PPT、或输入 /iceray-ppt-paseo、或提到“Neon 做初版 + DeepSeek 审查 + Fable 精修 PPT”时使用。
user-invocable: true
argument-hint: "[--tier 1|2|3] [--auto-fable] [--minutes <时长>] [--profile <name>] <主题、要求或资料路径>"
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
| **主驾 / 写手**：Neon | `neon` | `antigravity` / `gemini-4-neon`<br>thinking `high`，mode `full-access` | 说人话、量大管饱、长文本消化强、写作与结构化叙事极佳、性价比高 | **默认当前主会话**；通读资料、定角度与故事线、终审证据、按需写配套小工具/数据分析脚本、选定高审美视觉底子与高清圈注配图、写讲稿、**以“可直接上台汇报的准终稿”标准全力做出高水准 `v1` PPT**、打包瘦身交接包、验收终稿 | **绝不抱着“反正只是初稿后面有 Fable 兜底”的心态敷衍排版**；不把未定稿或糙版扔给 Fable |
| **速审员 / 补洞手**：DeepSeek | `deepseek` | `claude` / `deepseek-flash`<br>thinking `max`，mode `bypassPermissions` | **速度飞快、极便宜**、适合多角度挑刺、并行补洞、机械核对 | 独立复读原始资料补盲区、逐条核查事实与逻辑漏洞、快速整理/抽取数据、**送 Fable 前给 PPT v1 做低成本预检**、Fable 交卷后做终版事实与页码核对 | 不负责高阶视觉审美重设计 |
| **美术总监**：Fable 5.2 | `fable` | `claude` / `Claude Fable 5.2`<br>thinking `high`，mode `bypassPermissions` | **审美天花板**（版式节奏、信息层级、学术/专业配色、克制留白、信息图与视觉叙事） | **仅在最后一公里出场**：在 Neon 高水准 `v1` 成品的基础上做**单轮大师级视觉升维与精雕（Refine）**，把 85~90 分准终稿抬升到 98 分天花板水准 | **绝不从头做 PPT**；绝不把昂贵 token 浪费在替 Neon 修基础对齐/丑配色上；绝不读大批原始 PDF/文档；绝不为改错别字或调数字被再次唤醒 |

> 如果当前主会话不是 Neon（例如用户在 Fable 会话里触发本 skill），先提醒用户一次「本流程推荐用 Neon 当主驾最省钱」，再把重活经 `dispatch.sh ... neon` 派给 Neon，避免昂贵模型长期空转。
> 若用户点名了 `--profile <name>`：调用 `list_profiles`，按 paseo skill 的规则把 `provider/model` 传给 `dispatch.sh` 第二个参数，`thinkingOptionId` → `IP_THINKING`，`modeId` → `IP_MODE`；用户没点名时不要自行换掉默认模型。

---

## 2. Hard rules（Paseo 派工铁律，参照 `fable5.2-working-paseo`）

开 DeepSeek 和 Fable（以及需要派出的 Neon）**必须走 Paseo，绝不能自己另起炉灶**！以下规则优先级最高，任何阶段不得违反：

- **只用 `$SK/scripts/` 经 Paseo 开 agent、发消息、等待**（底层走命令行 `paseo run` / `paseo send`）。所有 DeepSeek 与 Fable 工人必须作为可见的 Paseo 子 agent 启动（标题 `[PPT/deepseek] <名字>` / `[PPT/fable] <名字>`，标签 `ip=worker`），让用户能在 Paseo UI 里实时看到进度、看日志、随时介入：
  1. ❌ **严禁用 Antigravity 原生 `invoke_subagent` / `swarm` / `run_workflow`** 代替 Paseo 去开 DeepSeek 或 Fable；
  2. ❌ **严禁在终端里自己直接运行 `claude` / `codex` / `agy` CLI 进程**（绕过 Paseo 管理、没有子会话、无 429 自动续做）；
  3. ❌ **严禁用 MCP 工具 `create_agent`** 开 Claude Code 系的 DeepSeek 或 Fable（会触发「Paseo 会话陷阱」导致子 agent 写进主脑会话文件，且 agy 调 `create_agent` 容易默认开成 `background:true` 隐藏后台）；
  4. ❌ **严禁开 `background:true` 隐藏工人**：必须走 `dispatch.sh`（底层 `paseo run --no-wait`，默认非后台可见），并在 brief 里提醒工人自己也不要开隐藏后台子任务。
- **开完 Claude Code 系工人（DeepSeek / Fable）自动核对会话独立性**：`dispatch.sh` 已内置调用 `check-session.sh`；若检测到共用会话会自动 `paseo stop` 报错退出，切勿绕过。
- **等回调，不轮询**：派出后立刻把 agent id 写进账本，然后挂后台守候把控制权交还系统/用户；Antigravity（Neon）主驾必须用 `$SK/scripts/watch-bg.sh`（`setsid -f` 脱离进程组 + 结束自动 `paseo send` 回调唤醒），Claude Code 主驾用后台 `watch.sh`。严禁前台 `sleep`、`paseo wait`、反复 `paseo ls`。
- **工人的汇报是证据，不是验收结论**：亲自读产出文件、跑验证脚本、看预览图后再推进下一步。
- **账本是唯一权威**：`.iceray-ppt/ledger.md` 随状态同步更新，每个任务独立工作文件夹（由 `workdir.sh` 管理 `TASK.md`）。

---

## 3. Fable 5.2 省钱五条铁律（Hard Guardrails）

Fable 5.2 与 Neon / DeepSeek **不在同一价格数量级**，以下规则为硬性红线：

1. **绝不从头做 PPT，高标准 `v1` 未达标不请 Fable**：Neon 必须先把 `v1` 做到**可直接上台汇报的 85~90 分准终稿水准**（内容论据锁稿、DeepSeek 预检过关、视觉底子干净、留白对齐严谨、无重叠溢出、图表与圈注清晰），绝不把粗糙半成品扔给 Fable 擦屁股。起点越高，Fable 才越省钱、越能做出惊艳上限。
2. **极简投喂（Context Diet）**：召唤 Fable 前，Neon 必须把所需内容精简打包到 `.iceray-ppt/fable_handoff/`（规范见 `$SK/references/fable-cost-guardrails.md`）：只放 v1 PPT 源码/脚本、v1 每页 PNG 渲染图、实际用到的配图素材（以及可选的模板/角标 Logo 文件）、以及 ≤150 行的 `HANDOFF.md`。**严禁**让 Fable 读取大体积原始 PDF、全量资料库或过程草稿。
3. **分档控制成本，动用前先确认**（除非用户显式传了 `--auto-fable`）：进入 Phase 4 前向用户简报交接包内容与推荐档位，确认后再派工：
   - **Tier 1（极省钱·样板间模式）**：Fable 只定整套视觉设计规范 + 改造母版 + 精修 **2~3 张最核心标杆页**（如封面、核心架构/方法页、重磅数据/证据对比页）；剩余常规页由 **Neon 严格沿用标杆页样式批量统一**。
   - **Tier 2（标准·全套单轮精修，默认）**：Fable 在 1 轮内完成整套 `v1` PPT 的全局审美升级 + 渲染自检 1 次即收工（最适合 6~15 页关键汇报）。
   - **Tier 3（超低成本·纯视觉诊断）**：Fable 只看 `v1` 的渲染 PNG 预览图，输出逐页精确的视觉问题诊断与代码级修改参数，由 **Neon 执行修改**。
4. **默认单次调用（Single-Pass）**：Fable 交付后，文字笔误、微调数字、增补页码、润色讲稿一律由 **Neon / DeepSeek 自己动手**，**禁止为小修小补再次唤醒 Fable**。
5. **返工上限 1 次且需用户批准**：仅当终版存在明显视觉硬伤时，才允许向用户说明具体问题并获批准后，向 Fable 发起最多 1 次定点返工。所有 Fable 调用由脚本自动登记进 `.iceray-ppt/fable_usage.log` 与账本。

---

## 4. 参数解析

1. `--tier 1|2|3`：指定 Fable 精修档位（未传时在 Phase 0 结合页数与场景推荐：6~15 页核心 Pre 默认 Tier 2；>15 页或预算敏感推荐 Tier 1；轻量内部汇报推荐 Tier 3）。
2. `--auto-fable`：允许 Phase 4 在满足锁稿条件后直接派给 Fable，无需停下来二次确认（仍严格执行 Context Diet 与单轮上限）。
3. `--minutes <时长>`：目标展示时长（如 `--minutes 5` 对应约 6~9 页、800~950 字口语讲稿；未传则从材料推断或向用户确认）。
4. `--profile <name>`：可选，覆盖默认模型为 paseo 中已配置的指定 profile（调用 `list_profiles` 展开后交给 `dispatch.sh`）。
5. 其余文本：PPT 主题、汇报要求、资料目录或说明文档路径。

---

## 5. 压缩或重启后的恢复协议

若上下文被压缩或 Paseo 重启，只要工作目录存在 `.iceray-ppt/` 或存在 `ip=worker` 标签的 agent，在做任何新操作前先执行：

1. 完整重读本文件（`$SK/SKILL.md`，路径也记在账本开头）。
2. 读取 `.iceray-ppt/ledger.md`、`.iceray-ppt/plan.md`、`.iceray-ppt/fable_usage.log`。
3. 运行 `paseo ls --label ip=worker` 与 `bash "$SK/scripts/workdir.sh" list` 和账本逐项对账，核实 `in_progress` 任务的实际状态。
4. **补挂后台守候**：Paseo 重启或主驾重启会带走挂在后台的 `watch.sh`；账本里每个 `in_progress` 且仍在运行的工人，重新挂一次 `watch-bg.sh`（Antigravity）或后台 `watch.sh`（Claude Code）。

---

## 6. 自适应六阶段工作流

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
   - **视觉底子与模板 / Logo 原则（不锁死模板，默认不加任何 Logo！）**：
     - **默认不锁死模板、不加任何学校/机构 Logo（包括清华 Logo）**：由执行 AI 按本次主题自由挑选最好看、最干净的底子与风格（如纯白极简底、偏淡黄/暖米纸底、清爽浅灰底、或深浅搭配的定制学术/杂志/科技风，每次都可按题材换风格）；**除非作者显式交代需要加 Logo，否则一律不加**；
     - **当作者明确说“使用清华模板”且未另给文件时**：直接使用本 skill 内置的标准清华模板 `$SK/assets/thu-templates/`（默认首选 `v3顶边白底16-9.pptx`，另有 `v3留边白底16-9.pptx`、`v2扁平16-9.pptx` 可选，用法见 `$SK/assets/thu-templates/README.md`）；
     - **当作者指定了其他模板文件（别的清华模板或其他机构/自定义模板）时**：以作者指定的模板为准；
     - **当作者只要求加 Logo 而未指定整套模板时**：可在好看的自定义底子上把 Logo 克制地放在页面一角；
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

### Phase 2：极速交叉审阅与补洞（经 Paseo 派 DeepSeek，可并行）

- **谁干**：**必须经 `$SK/scripts/dispatch.sh` 走 Paseo** 派 `deepseek` 工人（`claude/deepseek-flash`, thinking `max`；禁止走 `invoke_subagent` / `create_agent` / 本地裸跑 `claude`）。因为便宜且速度飞快，复杂题材可拆成 1~2 路并行（例如：一路做「事实核查与反驳挑刺」，一路做「盲区深挖与补充论据」）。
- **怎么做**：
  1. 复制 `$SK/templates/deepseek-audit-brief.md` 到 `.iceray-ppt/briefs/T2-audit.md` 并填满（源材料路径、Neon 的初稿与证据表路径、审查要求、输出路径）。
  2. 派工前可先跑 `bash "$SK/scripts/workdir.sh" list` 对照已有文件夹；然后经 Paseo 派工、登记账本并挂后台守候（详规见 §7）：
     ```bash
     id=$(bash "$SK/scripts/dispatch.sh" T2-audit deepseek .iceray-ppt/briefs/T2-audit.md --workdir ds-audit)
     # Antigravity (Neon) 主驾：
     bash "$SK/scripts/watch-bg.sh" "$id" ds-audit
     # Claude Code 主驾则在后台跑：bash "$SK/scripts/watch.sh" "$id"
     ```
- **验收标准**：DeepSeek 必须交付带明确出处的：
  - **挑刺清单**：证据不牢、数字/页码有出入、逻辑断层、存在反例或替代解释的条目；
  - **补洞清单**：原资料中被 Neon 遗漏的高价值角度、数据对比或关键案例；
  - **保留建议**：逐条标注 `铁证保留` / `需补充佐证` / `建议剔除`。

---

### Phase 3：终审锁稿 + 可选配套产出 + 高水准 PPT `v1`（准终稿标准）+ 预检（Neon 主导，DeepSeek 预检）

**核心心态红线**：不要把 `v1` 当成“凑合能看、等 Fable 来救的草稿”！Neon 必须按照**“哪怕没有 Fable、这一版直接拿上台就能拿高分”的 85~90 分准终稿标准**全力打磨 `v1`——内容 100 分、叙事 100 分、视觉与排版也做到 Neon 自身能力的最高水准。只有 `v1` 足够扎实、克制、干净，Fable 才能把全部昂贵算力花在真正的画龙点睛与艺术级升维上，而不是浪费钱修基础毛病！

1. **证据终审与锁稿（Neon）**：
   - 亲自对照原始资料复核 DeepSeek 的每条质疑与补充（不盲信二手结论）；
   - 形成最终锁定版 `.iceray-ppt/evidence_locked.md` 与定稿大纲 `.iceray-ppt/outline_locked.md`。

2. **可选配套产出（按需，Neon 主导）**：
   - 若本次任务包含配套小工具、实验验证、数据分析脚本或可视化图表，由 Neon 实现并用真实样本跑通测试（坚持客观准确，不造假、不硬编码）；
   - 截取清晰的真实运行结果图/图表，作为 PPT 核心展示素材。

3. **准备视觉底子、配图与设计参考（Neon）**：
   - **视觉底子与模板优先级**：默认自由选高审美底子且**不加任何 Logo**；用户明确说“用清华模板”且未给别的文件 → 直接用内置 `$SK/assets/thu-templates/v3顶边白底16-9.pptx`（或同目录其他变体）；用户给了其他模板 → 用用户指定的模板；
   - 裁切高分辨率原图/截图，并做好清晰的重点圈注（高对比红/强调色方框、局部放大对比、箭头标注）；
   - 如需引入特定 PPT 绘图参考或已有审美 skill（如学术图表去 AI 味规范），提炼最核心的 5~10 条要求放进后续 `HANDOFF.md`（详见 `$SK/references/ppt-pipeline-and-aesthetic.md`）。

4. **全力制作高水准准终稿 PPT `v1` + 口语讲稿（Neon）**：
   - **完整执行 `$SK/references/ppt-pipeline-and-aesthetic.md`（包括第 5 节的审美清单！）**——不要把色彩克制、留白呼吸、去 AI 卡片味、版式节奏变化都留给 Fable，Neon 在 `v1` 阶段就必须全部认真落地；
   - **头号去 AI 味红线（严禁小字堆砌！）**：**绝不要在页面标题上方/下方加那种「课程名 · 案例名 | 课程维度：xxx · xxx（xxx）」的 AI 眉标/面包屑小字**，也不要满页塞各种 `Tag`/`Badge` 胶囊小标签和细碎小字！页面标题干净利落直接写核心标题即可；
   - 选择**代码驱动管线**（优先 `python-pptx` 脚本生成，代码模块化封装色板/字体/栅格工具函数，每页独立函数，方便 Fable 直接在干净架构上精雕；也可按需选 HTML/Slidev/Marp）；
   - 严格匹配展示时长与信息密度：说人话、短句化、一页一个核心结论，图文比例舒适，零文字重叠/截断/图片拉伸；
   - 产出 `ppt_v1/build_ppt.py`（或对应源码）、`ppt_v1/slides_v1.pptx`、`ppt_v1/speaker_notes.md`，并导出每页 PNG 预览到 `ppt_v1/previews/`（无 LibreOffice 时跑几何/溢出审计脚本），**Neon 自己先逐页检查修到满意**。

5. **送 Fable 前的低成本预检（经 Paseo 派 DeepSeek）**：
   - 写 `.iceray-ppt/briefs/T3-precheck.md`（参考 `$SK/templates/deepseek-audit-brief.md`），**经 Paseo 派 `deepseek`** 速检 `ppt_v1/`（核对数字与引文 100% 忠实于 `evidence_locked.md`、查错别字与标点、核算讲稿时长、查 AI 眉标小字与碎字、查单页文字过密或逻辑不顺）：
     ```bash
     id=$(bash "$SK/scripts/dispatch.sh" T3-precheck deepseek .iceray-ppt/briefs/T3-precheck.md --workdir ds-precheck)
     bash "$SK/scripts/watch-bg.sh" "$id" ds-precheck   # Claude Code 主驾则后台跑 watch.sh
     ```
   - Neon 修复所有预检问题，确认 **Content Freeze（内容锁稿）**。

---

### Phase 4：Fable 5.2 最后一公里审美精修（预算闸门！）

先读 `$SK/references/fable-cost-guardrails.md`，严格按序执行：

1. **组装极简交接包 `.iceray-ppt/fable_handoff/`**：
   - 只放入必需文件：`HANDOFF.md`（≤150 行）、v1 生成源码、实际用到的 `assets/`（若需角标 Logo 或指定模板一并放入）、v1 渲染图 `previews/`；
   - **绝对剔除**原始大 PDF、全量资料与中间草稿。

2. **预算闸门确认**：
   - 若用户未传 `--auto-fable`，先向用户汇报：① 推荐/选定的档位（Tier 1 / 2 / 3）；② 交接包文件清单与总大小；③ 计划让 Fable 重点精修的视觉方向。获确认后再派工。

3. **单次经 Paseo 派工给 Fable 5.2**：
   - 复制 `$SK/templates/fable-refine-brief.md` 到 `.iceray-ppt/briefs/T4-fable-refine.md` 并填写（要求输出到 `ppt_final/`，不覆盖 `ppt_v1/` 便于前后对比）；
   - **必须经 `$SK/scripts/dispatch.sh` 走 Paseo** 派给 `fable`（禁止走 `create_agent` / `invoke_subagent` / 本地裸跑 `claude`；如已有关键页预览图，可附 `--image` 或让 Fable 直接读取交接包里的 `previews/`）：
     ```bash
     id=$(bash "$SK/scripts/dispatch.sh" T4-refine fable .iceray-ppt/briefs/T4-fable-refine.md --workdir fable-refine)
     bash "$SK/scripts/watch-bg.sh" "$id" fable-refine  # Claude Code 主驾则后台跑 watch.sh
     ```
   - 立刻在账本登记 agent id，交还控制权等回调。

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

## 7. Paseo 派工、守候与防坑规范（参照 `fable5.2-working-paseo`）

### 统一走脚本经 Paseo 派工
所有 DeepSeek / Fable / Neon 工人一律使用 `$SK/scripts/dispatch.sh`（底层命令行 `paseo run --provider ... --model ... --no-wait --json`），**绝不自己另起进程，也绝不走 MCP `create_agent` 或 Antigravity 原生 `invoke_subagent`**：
- **每个任务独立工作文件夹**：由 `$SK/scripts/workdir.sh` 管理 `.iceray-ppt/workdirs/<名字>/` 与 `TASK.md`，`<名字>` 同时是 Paseo 子会话标题（`[PPT/deepseek] <名字>`、`[PPT/fable] <名字>`）。同名已被其他任务占用时默认拒绝覆盖（退出码 `3`），同一任务延续需显式加 `--merge`。
- **绝不开隐藏后台工人**：`dispatch.sh` 走 `paseo run --no-wait`（默认非后台），确保每个 DeepSeek 与 Fable 都在 Paseo UI 的 subagent track 里可见。
- **并发纪律**：仅文件范围不相交的 DeepSeek 任务可并行（建议同时不超过 3~5 个）；Fable 永远串行且严格遵守 §3 预算上限。

```bash
# 派 DeepSeek 做审稿 / 补洞 / 预检（便宜飞快，文件不冲突时可并行）
id=$(bash "$SK/scripts/dispatch.sh" T2-audit deepseek .iceray-ppt/briefs/T2-audit.md --workdir ds-audit)

# 派 Fable 5.2 做最后一公里视觉精修（严格遵守 §3 预算闸门）
id=$(bash "$SK/scripts/dispatch.sh" T4-refine fable .iceray-ppt/briefs/T4-fable-refine.md --workdir fable-refine)
```

### Paseo 会话陷阱（为什么要强制走 `paseo run` + `check-session.sh`）
- Paseo 的 MCP 工具接口 `create_agent` 开同一 provider（`claude`）的子 agent 时，可能把调用者的 `config.providerOptions.extraArgs.resume` 复制给子 agent，导致子 agent 写进主脑的 Claude 会话 `.jsonl` 文件变成一条分支，重启后主脑可能误接到子 agent 的分支上。
- 命令行 `paseo run` 不复制 `providerOptions`，开出来的 DeepSeek / Fable 各自有独立会话文件，且在 Paseo 里仍是主驾的可见子 agent。
- `dispatch.sh` 对所有 `claude` 工人自动执行 `check-session.sh <id>` 校验，若检测到共用会话会立刻 `paseo stop` 并报错退出；`watch.sh --send` 发送消息前也会再次校验。排查全局可用 `bash "$SK/scripts/check-session.sh" --audit`。

### 后台守候（等回调，绝不轮询！）
- **主驾为 Antigravity（Neon）时**：Antigravity 没有 `run_in_background`，**严禁**把 `nohup ... &` 塞进同一条命令（会把工具步卡在 `CORTEX_STEP_STATUS_WAITING`）。必须用 `$SK/scripts/watch-bg.sh`（底层 `setsid -f` 完全脱离进程组，结束时自动 `paseo send "$PASEO_AGENT_ID"` 回调唤醒主驾）：
  ```bash
  bash "$SK/scripts/watch-bg.sh" "$id" ds-audit
  ```
- **主驾为 Claude Code 时**：用 Bash 后台模式运行：
  ```bash
  bash "$SK/scripts/watch.sh" "$id"
  ```
- **返工 / 续发消息**：一律走 `watch.sh <id> --send <消息文件>`（或 `watch-bg.sh <id> <任务名> --send <消息文件>`）。Paseo 投递 agent 间消息约有 2 秒排队延迟，切勿裸跑 `paseo send` 后马上 `wait`。

### 常见异常处理
- **429 / 限流**：`watch.sh` 自动指数退避并催促工人从断点续做；退出码 `4`（重试用尽）再报告用户。
- **流卡死（退出码 `5`）**：脚本已自动 `paseo stop`；先看 `paseo logs <id> --tail 30` 和产物文件，活已干完就直接验收，未干完则发简短续做说明。
- **非限流错误（退出码 `2`）**：看 `paseo logs <id> --tail 20` 和 `paseo inspect <id>`；若报 `SHARED_SESSION`，停止给该 agent 发消息并改用脚本新开。
- **查看已归档工人**：收尾 `paseo archive` 后普通 `paseo ls` 看不到，可用 `paseo ls -a --label ip=worker` 或 `paseo inspect <id> --json` 查阅。

---

## 8. 工作区目录约定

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
