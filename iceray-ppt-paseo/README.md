# iceray-ppt-paseo

用 paseo 编排的**通用三模型做 PPT 工作流**：把 **Neon**、**DeepSeek** 和 **Fable 5.2** 用在各自最擅长的环节上，既保证内容扎实、说人话、有据可依，又把最贵的 Fable 5.2 精准卡在最后一公里做视觉审美精修（Refine）。

适用于**任意需要高质量 PPT 的场景**：课程大作业 / 期末 Pre、论文精读汇报、组会分享、技术架构评审、调研报告、项目答辩、产品路演等。

```text
人 ── 确认范围 / 批准 Fable 精修档位 ──────────────────────────┐
                                                               ▼
主驾  Neon (antigravity / gemini-4-neon high)
      通读资料 → 说人话写故事线与论据 → 终审锁稿 → 可选配套工具/图表
      → 选定视觉底子与圈注配图 → 全力做出可直接上台的高水准 v1 PPT → 打包瘦身交接包 → 验收交付
          │ paseo run (多次/并行，极便宜)        │ paseo run (最后一公里，严控单次)
          ▼                                      ▼
速审  DeepSeek (claude / deepseek-flash max)   美术总监  Fable 5.2 (claude / Claude Fable 5.2 high)
      独立复读补盲区、事实挑刺、                 只在锁稿后出场，吃极简交接包
      v1 错别字/时长预检、终版事实核对           发挥顶级审美精修版式、层级、配色与核心图表
```

## 为什么这样分工

| 模型 | 强项 | 定位 | 成本策略 |
|---|---|---|---|
| **Neon** (`antigravity/gemini-4-neon`, `high`) | 说人话、量大管饱、写作与结构化表达极好 | 全程主驾 & 高水准 `v1` 作者 | 承担 80%+ 工作量，**按“可直接上台的 85~90 分准终稿”标准全力做好 `v1`**，不把糙稿甩给 Fable |
| **DeepSeek** (`claude/deepseek-flash`, `max`) | 速度飞快、极便宜、适合挑刺和并行补洞 | 交叉审稿员 & 机械预检员 | 放开用：二次深读补盲区、送 Fable 前把低级错误清零 |
| **Fable 5.2** (`claude/Claude Fable 5.2`, `high`) | 审美天花板（排版、信息图、学术/专业质感） | 最后一公里视觉精修师 | **极贵（非同一数量级）**：站在高水准 `v1` 的肩膀上，单轮把 85~90 分精雕到 98 分天花板 |

## Fable 5.2 三档省钱策略

可通过 `--tier 1|2|3` 指定，未指定时会在 Phase 4 前向用户报备并确认：

- **Tier 1（极省钱·样板间模式）**：Fable 只定整套设计规范 + 改造母版 + 精修 2~3 张最核心标杆页（封面、核心架构图、重磅数据对比页），其余常规页由 Neon 照着风格批量统一。
- **Tier 2（标准·全套单轮精修，默认）**：Fable 在单回合内对内容已锁定的 `v1` PPT 代码/版式做全局审美精修并渲染自检一次收工。
- **Tier 3（超低成本·纯视觉诊断）**：Fable 只看 `v1` 渲染图，输出逐页视觉诊断与代码修改参数，由 Neon 执行改动。

并且强制执行 **Context Diet（极简投喂）**：绝不把原始大 PDF 和过程草稿塞给 Fable；Fable 交付后的错别字/数值微调一律由 Neon/DeepSeek 自己改，绝不二次唤醒 Fable；每次调用自动记入 `.iceray-ppt/fable_usage.log`。

## 安装与使用

```bash
git clone https://github.com/iceray00/iceray-skill.git
bash iceray-skill/install.sh --agents iceray-ppt-paseo
```

重启 agent 后，在任意工作目录输入：

```text
/iceray-ppt-paseo [--tier 1|2|3] [--auto-fable] [--minutes 5] <你的 PPT 主题、要求或资料路径>
```

依赖、验证、手动安装和卸载见 [INSTALL.md](INSTALL.md)。

## 目录结构

```text
SKILL.md                               主工作流与硬规则（paseo skill 格式）
scripts/init.sh                        初始化 .iceray-ppt/、预检 paseo / 三模型 / 会话状态 / 本地 PPT 工具链
scripts/dispatch.sh                    经 paseo run 派工（deepseek / neon / fable / profile），含独立工作目录、会话隔离校验与 Fable 预算日志
scripts/workdir.sh                     管理工人独立工作文件夹 .iceray-ppt/workdirs/<名字>/ 与 TASK.md（防撞名与合并登记）
scripts/check-session.sh               核对 Claude Code 子 agent 会话独立性（支持 <id> / --caller / --audit，避开 Paseo 会话陷阱）
scripts/watch.sh                       守候子 agent（429 退避续做、卡死打断、共享会话保护）
scripts/watch-bg.sh                    专为 Antigravity (Neon) 封装的 setsid 脱离式后台守候与自动回调
templates/ledger.md                    任务进度与 Fable 预算账本模板
templates/evidence-matrix.md           通用论据与素材出处核验表模板
templates/deepseek-audit-brief.md      DeepSeek 交叉审阅 / 补洞 / 预检 Brief 模板
templates/fable-refine-brief.md        Fable 5.2 最后一公里视觉精修 Brief 模板
assets/thu-templates/                  内置清华标准 16:9 模板（仅用户明确要求“用清华模板”时按需选用，默认不强套）
references/ppt-pipeline-and-aesthetic.md  代码化 PPT 管线、配速、圈注与去 AI 味视觉精修清单
references/fable-cost-guardrails.md    Fable 5.2 极简上下文打包规范与 Tier 1/2/3 决策树
```
