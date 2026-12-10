# 安装 iceray-ppt-paseo（写给替用户配置的 AI agent）

通用步骤见仓库根目录的 [INSTALL.md](../INSTALL.md)。这里是 `iceray-ppt-paseo` 特有的依赖与验证步骤。每一步都看输出；失败就停下来把原始输出告诉用户，不要绕过。

## 依赖

| 依赖 | 用途 | 检查 |
|---|---|---|
| paseo（daemon 在运行） | 启动和管理子 agent | `paseo status` |
| Antigravity，能用 `gemini-4-neon` | 主驾 / 主力写手（推荐直接在此会话中触发本 skill） | `paseo provider models antigravity` |
| paseo 的 `claude` provider 下有 `deepseek-flash` | 速审员与补洞手 | `paseo provider models claude` |
| paseo 的 `claude` provider 下有 `Claude Fable 5.2` | 最后一公里 PPT 视觉审美精修 | `paseo provider models claude` |
| `bash`、`jq`、`perl`、`python3` | 编排脚本与代码化 PPT 生成 | `command -v jq perl python3` |
| Python `python-pptx`、`Pillow`（推荐） | 代码驱动生成与套用 `.pptx` 模板、图片圈注 | `python3 -c "import pptx, PIL"` |
| `libreoffice`/`soffice`、`pdftoppm`（可选，推荐） | 将 `.pptx` 转为每页 PNG 预览图供视觉精修与验收 | `command -v soffice pdftoppm` |

缺依赖时不要擅自替用户改模型配置、密钥或 provider；把缺什么如实告诉用户。

## 安装

```bash
git clone https://github.com/iceray00/iceray-skill.git
bash iceray-skill/install.sh --agents iceray-ppt-paseo
```

这条命令会把 skill 复制到两个位置（与 paseo 自带 skill 的位置一致）：
- `<Claude Code 配置目录>/skills/iceray-ppt-paseo/`（默认 `~/.claude/skills/iceray-ppt-paseo/`）
- `~/.agents/skills/iceray-ppt-paseo/`（Antigravity / Codex 等 provider 从这里读取）

**不注册钩子，不改 `settings.json`，不改 paseo 的配置** —— 未触发时对其他会话没有任何影响。

## 验证

```bash
CFG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SK="$HOME/.agents/skills/iceray-ppt-paseo"

ls -l "$SK/SKILL.md" "$SK/scripts/"
ls -l "$CFG/skills/iceray-ppt-paseo/SKILL.md"

# 在临时目录跑一次预检（[FAIL] 表示缺关键依赖，[info] 为可选工具提示）
d="$(mktemp -d)" && bash "$SK/scripts/init.sh" "$d"; rm -rf "$d"

# 会话共用情况检查（只读）
bash "$SK/scripts/check-session.sh" --audit
```

## 装完告诉用户

- 已经开着的 agent 会话需要**重启**才会加载新 skill。
- 推荐在 **Antigravity (`gemini-4-neon` high)** 会话里调用最省钱：输入 `/iceray-ppt-paseo <你的 PPT 主题、要求或资料目录>`。
- 可选参数：`--tier 1|2|3`（控制 Fable 精修预算档位）、`--auto-fable`（锁稿后自动派给 Fable 不再二次确认）、`--minutes <时长>`（指定汇报时长）。
- 流程会在工作目录生成 `.iceray-ppt/`（计划、账本、论据表、交接包、Fable 调用审计日志），若在 git 仓库内会自动加入 `.git/info/exclude`。
- 把预检中的 `[warn]` / `[FAIL]` 原样转告用户。

## 卸载

```bash
rm -rf "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/iceray-ppt-paseo" "$HOME/.agents/skills/iceray-ppt-paseo"
```
