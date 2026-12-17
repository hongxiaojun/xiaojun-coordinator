# 自治维护与自动迭代工厂协议（Option 2 + Tier A）

> 适用于进入维护与优化期的项目：基于 Git 隔离 `worktree`、跨模型对抗审查、双向拒收/红测上诉学习、二次终审、分级 SemVer 发布与 `QUIET_GREEN` 真实收敛。

## 1. 四级抢占优先级队列（`AUTO_BACKLOG.jsonl`）

| 优先级 | 来源 | 准入规则 | 调度策略 |
|---|---|---|---|
| **`P0_USER`** | 用户通过 `xj auto inbox --p0` 提交的 bug/需求/优化 | 无条件最高优 | **绝对抢占**：立刻唤醒 `QUIET_GREEN`，排在一切自动发现项之前 |
| **`P1_BUG`** | 跨模型审查者（CodeBuddy / Codex）发现的真实缺陷 | **No-Repro, No-Bug**：须附可复现失败命令或实证 | 高优先修复并触发 `Bug-to-Immunity` |
| **`P2_OPT`** | 高杠杆结构优化（性能/可靠性/架构债） | 须带量化依据且不违背项目章程 | 排在 P0/P1 之后 |
| **`P3_NIT`** | 纯风格挑刺 | 记为 `DEFERRED_NIT` | **永不自动修改或触发发版** |

## 2. 六步跨模型对抗闭环

1. **一审提出（Finder：CodeBuddy / Codex）**：运行 `xj auto finder-prompt` 自动注入已拒指纹黑名单、项目章程与 `XLEARN` 校准教训，对干净基准分支只读审查并提单（重复已拒指纹被机械拦截）。
2. **Owner 评估（Grok / Claude：`_pm`/`_lead`/`_dev`）**：
   - `ACCEPT`：进入隔离 `git worktree` 按 TDD（先 RED 后 GREEN）修复，**绝不触碰用户当前未提交的功能分支**。
   - `REJECT`：必须填写 `reason_code`（`FALSE_POSITIVE`/`BY_DESIGN`/`OUT_OF_SCOPE`/`COST_GT_BENEFIT`/`NO_REPRO`）与硬证据，入账 `AUTO_DISPUTES.jsonl` 并自动发 `XLEARN`（`adversarial_cal`）让提出者学习。
3. **双向校准 · 30 秒红测上诉（Option 2）**：若提出者认为 Owner 偷懒误拒，可跑 `xj auto appeal --repro-cmd "<cmd>"`；`_tom` 独立执行复现命令，确认失败（`rc != 0`）即**强制推翻 `REJECTED -> ACCEPTED`** 并给原 Owner 发 `XLEARN` 校准。
4. **二次终审（`_tom` + 异构盲审）**：运行全量 `test_cmds` + `xj check` + diff 审查；连续 2 次 `FAIL` 自动升级 **`ESCALATED_TO_USER`** 防止返工死循环。
5. **Bug-to-Immunity 跨仓免疫（Option 2）**：真实 `P1` 缺陷过审时附 `--immunity-candidate`，自动沉淀为全局 `Track A`（`compile_target: xj_check`）免疫规则，惠及名下所有项目。
6. **分级自动发布（Tier A，由 `_ship` 执行）**：
   - **`patch`（`vX.Y.Z+1`）**：diff ≤ 300 行、非高危、未超当日发版上限、全测试与二审通过 → 在隔离 `worktree` 自动升配置内全部 `version_files` + 更新 `CHANGELOG.md` + 打 tag + 快进更新 `base_branch` 并推送 `origin`，次日输出 ≤100 字发版简报。
   - **`minor` / `major` / 高危 / 超 300 行**：停在 **`READY_FOR_RELEASE_RC`**，等你一句确认后放行。

## 3. 真实收敛态与急停熔断

- **`QUIET_GREEN`**：`P0 == 0` 且待办 `P1/P2 == 0` 且连续 2 轮干净审查 → 自动降频为周巡，直到 `HEAD` 有新提交或你丢入新 `P0_USER` 自动唤醒。
- **一键急停**：`xj auto pause`（创建 `.xiaojun/AUTO_PAUSE`）立刻全局停机；`xj auto resume` 恢复。
- **跨仓总控**：`xj auto status --all` 一眼查看 `memory/REPOS.txt` 中所有维护期项目态势。
