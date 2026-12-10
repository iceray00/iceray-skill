# iceray-skill

iceray 的 Claude Code skill 合集。每个顶层目录是一个独立的 skill，可以单独安装。

| Skill | 做什么 |
|---|---|
| [`fable5.2-working`](fable5.2-working/README.md) | 多 agent 总管工作流：Claude Code（Fable 5.2 / Opus 5.5）当主脑做策划、提问和验收，实现全部经 paseo 派给 Codex，429 自动续做 |
| [`fable5.2-working-paseo`](fable5.2-working-paseo/README.md) | 上一个的 paseo 版，写成 paseo 编排 skill 的样子：`/fable5.2-working-paseo <任务>` 带参数调用、Prerequisites / Hard rules / Workflow 骨架、可用 paseo 的 agent profile，和 paseo 自带的 skill 装在同样的两个位置。并且避开 paseo 的会话陷阱：只用命令行 `paseo run` 开 agent、核对子 agent 没有共用主脑的 Claude Code 会话、监工回报一次就结束、重启后补挂守候和读回分支 |
| [`multi-agent-lead`](multi-agent-lead/README.md) | 通用英文版多 agent 总管工作流：模型无关、去掉特定别名硬编码，同时原生支持 `paseo`（Codex / Claude Code）与 `agy`（Google Antigravity CLI）双后端，含 429 自动退避续做、`--resume` 返工、独立任务目录、防压缩账本与 paseo 会话隔离检查 |
| [`iceray-ppt-paseo`](iceray-ppt-paseo/README.md) | 通用三模型做 PPT 工作流（paseo 编排）：Neon（`antigravity/gemini-4-neon high`）当主驾读资料、说人话写作、按需写配套脚本并按准终稿标准全力做出高水准 `v1` PPT；DeepSeek（`claude/deepseek-flash max`）极速交叉审阅、补洞与低成本预检/终检；Fable 5.2（`claude/Claude Fable 5.2 high`）站在高起点上只在最后一公里按档位（Tier 1/2/3）做大师级视觉精修，严控高价模型成本 |

## 安装

```bash
git clone https://github.com/iceray00/iceray-skill.git
bash iceray-skill/install.sh --list            # 看有哪些 skill
bash iceray-skill/install.sh fable5.2-working  # 装其中一个（可写多个，--all 装全部）
```

只复制文件，不改 `settings.json`、不加钩子。skill 会被复制到 `~/.claude/skills/<skill>/`（设了 `CLAUDE_CONFIG_DIR` 则在其下，也可用 `--config-dir` 指定）。加 `--agents` 会另外装一份到 `~/.agents/skills/<skill>/`，给 paseo 里的 Codex 等 agent 用。装完重启 Claude Code，输入 `/<skill 名>` 使用。

**让 AI 替你装**：把 [INSTALL.md](INSTALL.md) 交给它。各 skill 特有的依赖和验证方法在它自己目录的 `INSTALL.md` 里。

## 仓库约定

```text
<skill 名>/
  SKILL.md        必需。frontmatter 里的 name 与目录名一致
  README.md       给人看的介绍
  INSTALL.md      可选。这个 skill 特有的依赖、验证、卸载（写给 AI）
  ...             脚本、模板、参考资料
install.sh        通用安装脚本
INSTALL.md        通用安装指南（写给 AI）
```

skill 的内容不写死任何机器路径或个人信息：脚本按自己的位置定位，装到哪都能用。
