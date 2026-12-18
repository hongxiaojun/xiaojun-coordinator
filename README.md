# _xiaojun 跨 CLI 协调员

单一事实源：`AGENTS.md`。三个 CLI 入口只负责原生格式适配，不复制完整规则。
学习与上下文 v2 的细则在 `protocols/learning.md` 和 `protocols/collaboration.md`。
跨 CLI 启动、团队介绍、切换话术和排障见 `USAGE.md`。
没有最佳方案时的先例调研规则见 `protocols/research.md`。
这套团队的构建过程和可复用经验见 `BUILD_RETROSPECTIVE.md`。

## 已适配

| CLI | Agent 入口 | 技能入口 |
|---|---|---|
| Claude Code | `~/.claude/agents/_xiaojun.md` | `~/.claude/skills/xiaojun-coordinator` |
| CodeBuddy | `~/.codebuddy/agents/_xiaojun.md` | `~/.codebuddy/skills/xiaojun-coordinator` |
| Grok Build | `~/.grok/agents/_xiaojun.md` | `~/.grok/skills/xiaojun-coordinator` |
| Codex | `~/.codex/AGENTS.md`（读正本扮演，无子代理） | — |

## 项目成员

| Agent | 角色 | 正本 |
|---|---|---|
| `_xiaojun` | 总协调 / 调研编排 | `AGENTS.md` |
| `_pm` | 产品经理 | `members/_pm/AGENTS.md` |
| `_lead` | 技术负责人 | `members/_lead/AGENTS.md` |
| `_dev` | 工程实现编码师 | `members/_dev/AGENTS.md` |
| `_tom` | 代码审计师 / 质量门 / 记账 | `members/_tom/AGENTS.md` |
| `_hw` | 硬件改造与固件开发 | `members/_hw/AGENTS.md` |
| `_ship` | 发布运维 | `members/_ship/AGENTS.md` |
| `_mirror` | 语义对齐监督（只读旁路，每轮） | `members/_mirror/AGENTS.md` |
| `_watch` | 沟通监察（只读旁路，每日，只对用户） | `members/_watch/AGENTS.md` |

完整交接、ACK、决策权和清理规则见 `protocols/collaboration.md`；
完成四态、七行卡与验证层级见 `AGENTS.md` 的「完成定义」。
范围取消、冻结和 `SCOPE.jsonl` 账本见 `protocols/scope.md`。
复盘、经验晋升、度量和回滚见 `protocols/learning.md`。
硬件改造风险分级和刷机门禁见 `protocols/hardware.md`。
已登记发布入口见 `protocols/release.md`。
每日结算、记账口径和沟通审核见 `protocols/daily.md`。

## 使用

`./install.sh` 会完成全部安装：技能软链、agent 入口（`agents/entries/`，
薄入口读正本）软链到 `~/.claude/agents/` 等目录、Linux systemd 单元软链。
新机器直接 clone 后跑一遍即可，不再需要 `scripts/deploy/deploy.sh` 从旧机推送。

首次进入项目时初始化共享状态：

```bash
~/xiaojun-coordinator/init-project.sh
```

状态写入 `<repo>/.xiaojun/`，三个 CLI 共享。

范围取消后想知道「还有谁在动已取消的文件」，跑机器闸：

```bash
~/xiaojun-coordinator/scripts/scope-check.sh                 # 工作区
~/xiaojun-coordinator/scripts/scope-check.sh --base origin/main
```

退出码 `0` 通过，`1` 有交集，`2` 数据或用法错误。规则见 `protocols/scope.md` §6。

```text
<repo>/.xiaojun/
  ACTIVE_CONTEXT.md
  STATE.md
  DECISIONS.jsonl
  ALIGNMENT.jsonl
  LEDGER.jsonl
  CHECKPOINT_INDEX.jsonl
  LATEST_CHECKPOINT
  checkpoints/
  artifacts/
    research/
    hardware/
    release/
    alignment/
    daily/
  retrospectives/
  memory/
    LESSONS.jsonl
    METRICS.jsonl
    candidates/
```

关闭任务时按 `templates/metrics-record.json` 写一条 `METRICS.jsonl`。
每日 22:10 `_tom` 写 `LEDGER.jsonl` 一行（只有数字），22:30 `_watch` 写
`artifacts/daily/DAILY-YYYYMMDD.md`（只有叙述），顺序不可反。

启动以 `SKILL.md`「启动」节为准。卡上的 `state_version` 和 `last_decision_id`
与账本一致时，只读 `ACTIVE_CONTEXT.md`。不要加载完整聊天历史或全部日志。
这是本地规则，不是四家 CLI 的官方最佳实践。

```bash
claude --agent _xiaojun
codebuddy --agent _xiaojun
grok --agent _xiaojun
```

成员也可单独调用：

```bash
claude --agent _pm      # 产品经理
claude --agent _lead    # 技术负责人
claude --agent _dev     # 工程实现
claude --agent _tom     # 审计 / 质量门 / 记账
claude --agent _hw      # 硬件改造 / 固件刷写
claude --agent _ship    # 发布运维 / 已登记入口
claude --agent _mirror  # 语义对齐（每轮）
claude --agent _watch   # 沟通监察（每日）
```

CodeBuddy 与 Grok 把 `claude` 换成对应命令即可。

无头模式：

```bash
claude --agent _xiaojun -p "协调这个任务"
codebuddy --agent _xiaojun -p "协调这个任务"
grok --agent _xiaojun -p "协调这个任务"
```

## 验证

```bash
grok inspect --json | jq '.agents[] | select(.name | test("^_(xiaojun|mirror|watch|pm|lead|dev|tom|hw|ship)$"))'
for cli in .claude .codebuddy .grok; do
  for name in _xiaojun _mirror _watch _pm _lead _dev _tom _hw _ship; do
    test -f "$HOME/$cli/agents/$name.md"
  done
done
```

## 维护

1. 只修改本目录的 `AGENTS.md`、`SKILL.md` 和模板。
2. 重新运行 `./install.sh` 刷新三个 CLI 的技能软链。
3. 若移动本目录，先更新三个 agent 入口中的正本路径。
4. 不把 `DECISIONS.jsonl`、审计证据或项目状态提交到本模板目录。

## 上下文与学习

- 最多 3 个活跃任务、1 个主目标；超出排队。
- checkpoint 写入 `checkpoints/CP-*.md`，只增不改，并刷新 `ACTIVE_CONTEXT.md`。
- 交接摘要限 300–400 字，附产物路径、哈希和 `state_version`。
- 每 3 次交接或阶段结束，`_tom` 做一次流程审计。
- 每天 22:10 出账、22:30 出日报；这两个时点是结算截止线，不是定时器——
  没有会话就不会结算，缺日一天补一份。
- 每 6 次交接、10 条决策或阶段结束，`_xiaojun` 先写 checkpoint 再换会话。
- 每个关闭任务必须复盘；经验状态为 `candidate` -> `validated` -> `adopted` ->
  `deprecated`。
- 没有最佳方案时先做先例调研；找不到也要记录负证据，不能凭感觉定案。
- 角色不能自批 playbook；项目内规则不得直接污染全局 `playbooks/`。
- 没有改善返工率、漂移率或周期时间，就回滚。
- 这是外置记忆和流程进化，不是模型权重训练；不读取 playbook 就不会生效。

## 运行期约定

- `ACTIVE_CONTEXT.md`、`STATE.md`、checkpoint 索引、`LESSONS.jsonl` 和
  `METRICS.jsonl` 只有 `_xiaojun` 能写。
- 单写者三处例外：`ALIGNMENT.jsonl` 只有 `_mirror` 写，`LEDGER.jsonl` 只有 `_tom` 写，
  `artifacts/daily/` 只有 `_watch` 写；`_xiaojun` 对这三处只读。
- 决策 owner 提交 payload，`_xiaojun` 写入 `DECISIONS.jsonl`。
- 上下文压缩前写不可变 checkpoint，并刷新 `ACTIVE_CONTEXT.md`。
- 任务关闭必须有复盘，或明确记录“无需复盘”的理由。
- TDD 与奥卡姆剃刀是硬门禁。
- 谁创建，谁清理；证据归档，垃圾删除。

## 自动备份

`backup.sh` 把框架代码与 `artifacts/` 产物提交并推到私有远程，幂等：
没有改动只记日志、不产生空提交；推送失败会在下次运行自动重试。

由 `launchd` 每天 12:40 与 23:10 触发（`cron` 在本机没有运行，且
`StartCalendarInterval` 支持睡眠唤醒后补跑）。安装：

```bash
cp launchd/com.xiaojun.coordinator-backup.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.xiaojun.coordinator-backup.plist
```

验证与排障：

```bash
launchctl list | grep coordinator          # 第二列是上次退出码，0 为正常
tail -5 ~/Library/Logs/xiaojun-backup.log  # macOS。每日结果：CLEAN / COMMIT / PUSH / FAIL
launchctl kickstart -k gui/$(id -u)/com.xiaojun.coordinator-backup  # 立刻跑一次
```

plist 用 `$HOME` 启动 `backup.sh`，不写死家目录。脚本自己写日志：macOS 在
`~/Library/Logs/xiaojun-backup.log`，Linux 在
`${XDG_STATE_HOME:-~/.local/state}/xiaojun/xiaojun-backup.log`。

Linux（systemd）使用 `systemd/xiaojun-coordinator-backup.{service,timer}`，由 `./install.sh` 自动软链到 `~/.config/systemd/user/`：

```bash
./install.sh
systemctl --user enable --now xiaojun-coordinator-backup.timer
systemctl --user list-timers xiaojun-coordinator-backup.timer
```

## v3 RSI 自演化与机械底座（`scripts/xj`）

所有写锁、账本追加、锚点同步、上下文编译、经验状态机、跨角色互学、AIMD 通信遥测与元进化门禁统一由零依赖 Python 3 CLI `scripts/xj` 执行：

```bash
~/xiaojun-coordinator/scripts/xj check                                # 机械免疫门禁（账本/锚点/范围/bash3.2/密钥/SSH/槽位）
~/xiaojun-coordinator/scripts/xj sync                                 # 单向同步 STATE 与 ACTIVE_CONTEXT 锚点
~/xiaojun-coordinator/scripts/xj lease acquire --cli grok --session s1
~/xiaojun-coordinator/scripts/xj ctx compile --task TASK-... --role product_manager --goal "..." --mode C
~/xiaojun-coordinator/scripts/xj evals validate                       # 校验黄金回放真题库（evals/golden/）
~/xiaojun-coordinator/scripts/xj evolve brief                         # ≤100 字晨间进化简报
```

- **动态用户认知图谱**：将 `memory/user/USER_MODEL.example.yaml` 复制为 `memory/user/USER_MODEL.yaml`（已纳入 `.gitignore`，仅存本机不进公开仓库）。
- **离线夜间蒸馏与周度元进化（Grok / Claude 执行变异 → CodeBuddy / Codex 跨家族盲评）**：
  - macOS：`launchd/com.xiaojun.coordinator-evolve.plist`（每日 22:40）与 `launchd/com.xiaojun.coordinator-evolve-meta.plist`（每周日 22:50）。
  - Linux：`systemd/xiaojun-coordinator-evolve.{service,timer}` 与 `systemd/xiaojun-coordinator-evolve-meta.{service,timer}`。
- **自治维护与自动发版工厂（`protocols/auto-iter.md` + `xj auto`）**：
  - 基于 Git 隔离 worktree 跨 Agent 巡检找 Bug / 提优化 → 责任人评估（接则 TDD 修复，拒则写理由经 `XLEARN` 喂提出者，提出者可用 30 秒 RED 测试反证申诉）→ 二次独立复审 + Bug-to-Immunity 全局免疫编译 → `_ship` 按 Tier A 策略自动发 `patch` 版本（`minor`/`major`/高危停在 `READY_FOR_RELEASE_RC` 等用户拍板），直到连续两次独立审计 0 Bug 进入 `QUIET_GREEN`。
  - **用户插队最高优先级**：`~/xiaojun-coordinator/scripts/xj --repo <repo> auto inbox --p0 --title "..." --detail "..."` 立即唤醒 `QUIET_GREEN` 并抢占全部自动巡检队列。
  - 跨项目总控台：`~/xiaojun-coordinator/scripts/xj auto status --all`（全局 `memory/REPOS.txt` 登记清单，仅本机保存）。
  - 每日定时巡检：`launchd/com.xiaojun.coordinator-auto-iter.plist`（macOS 每日 22:00）与 `systemd/xiaojun-coordinator-auto-iter.{service,timer}`（Linux 每日 22:00）。
- **`_ship` 7 天非付费账号机会窗口自动重签（`xj ship` + `protocols/release.md`）**：
  - 逐台设备独立 168h 倒计时 + 每 2 小时轻量探测（`launchd/com.xiaojun.coordinator-resign.plist` + `scripts/xj-resign-watch.sh`）：剩余 >48h 零开销跳过；≤48h 且设备就绪自动单台续签并输出脱敏 `REL-RESIGN-*.md`；≤24h 离线自动桌面提醒；失败 6h 退避防风控；支持与 `xj auto` 发版联动并在 `xj auto status --all` 同屏展示每台剩余小时数。
- **全量回归自测**：

```bash
bash scripts/xj.test.sh && bash scripts/xj-phase2.test.sh && bash scripts/xj-phase3.test.sh && \
bash scripts/xj-auto.test.sh && bash scripts/xj-ship.test.sh && \
bash scripts/net-gate.test.sh && bash scripts/net-snap.test.sh && bash scripts/backup.test.sh
```
