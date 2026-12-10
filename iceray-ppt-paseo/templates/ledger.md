# iceray-ppt-paseo 任务与预算账本

- Skill 目录：`<SKILL_DIR>`（压缩或重启后请完整重读 `<SKILL_DIR>/SKILL.md`）
- 汇报主题 / 场景：
- 目标时长 / 页数预算：
- 视觉底子 / 风格方向：（不锁死单一模板，由 AI 按主题自由选择，如纯白极简 / 偏淡黄暖米纸底 / 浅灰工程风等）
- 角标 Logo：（默认不加；仅当作者显式交代时填写具体 Logo 与角落位置）
- Fable 精修档位：`Tier 2`（可选 `Tier 1 样板间` / `Tier 2 全套单轮` / `Tier 3 视觉诊断`）
- Fable 已用次数：`0`（预算硬上限：默认 `1`，仅在明显视觉硬伤且用户批准后最多 `+1`）

## 任务状态表

| 任务 ID | 阶段 | 目标与验收标准 | 角色 / agent id | 状态 | 产物 / 证据 | 下一步 |
|---|---|---|---|---|---|---|
| T0 | Phase 0 | 初始化与定盘 | Neon（主驾） | `queued` | `.iceray-ppt/plan.md` | 确认边界 |
| T1 | Phase 1 | 资料深读、定调与论据初稿 | Neon（主驾） | `queued` | `.iceray-ppt/evidence.md` | 派 DeepSeek 交叉审阅 |
| T2 | Phase 2 | 交叉审阅、事实核查与盲区补洞 | DeepSeek / - | `queued` | `.iceray-ppt/briefs/T2-audit.md` | Neon 终审锁稿 |
| T3 | Phase 3 | 锁稿 + 可选配套产出 + PPT v1 + 预检 | Neon + DeepSeek | `queued` | `ppt_v1/` | 打包 `fable_handoff/` |
| T4 | Phase 4 | 最后一公里视觉审美精修（需预算确认） | Fable 5.2 / - | `blocked` | `ppt_final/` | Neon/DeepSeek 终验 |
| T5 | Phase 5 | 终验、小修、归档与交付 | Neon + DeepSeek | `blocked` | 终版交付清单 | 结束 |

> 状态枚举：`queued`、`blocked`、`in_progress`、`verification`、`accepted`、`rework`、`failed`、`expired`。
