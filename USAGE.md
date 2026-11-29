# _xiaojun 团队 · 跨 CLI 使用指南

## 1. 这是什么

`_xiaojun` 是一个总协调助理，不是单打独斗的编码 agent。它把任务拆给
`_pm`、`_lead`、`_dev`、`_tom`，用项目内 `.xiaojun/` 状态目录协调交接、
决策、审计、复盘和清理。

你可以用 Claude Code、CodeBuddy 或 Grok Build 启动同一套团队。三个 CLI
共享项目状态，但同一时间只允许一个 CLI 写入。

## 2. 团队介绍

| Agent | 角色 | 主要职责 | 不负责 |
|---|---|---|---|
| `_xiaojun` | 总协调 | 任务图、路由、上下文、状态、升级、调研编排、清理闭环 | 技术裁决、业务取舍 |
| `_pm` | 产品经理 | 目标、范围、优先级、可测试验收标准、需求契约、竞品调研 | 技术方案、代码实现 |
| `_lead` | 技术负责人 | 架构、接口、任务拆解、测试策略、技术取舍、技术先例调研 | 改需求、代写完整实现 |
| `_dev` | 工程实现 | TDD 编码、自测、交付说明、API/实现调研、清理自己的产物 | 改验收标准、改架构边界 |
| `_tom` | 代码审计师 / 质量门 / 记账 | 独立审计、风险定级、PASS/FAIL、安全先例调研、流程审计、经验复核、每日 22:10 记账（只出数字） | 代写功能代码、替用户接受风险、写日报正文 |
| `_hw` | 硬件改造与固件开发 | 设备评估、开源固件调研、稳定固件选择、局域网/ADB/fastboot 刷入、验证与回滚 | 改需求、写完整宿主应用、替用户接受风险 |
| `_ship` | 发布运维 | 执行已登记的发布入口，留下可复跑证据 | 改产品、改入口脚本、刷固件、自审 |
| `_mirror` | 语义对齐监督（只读旁路） | 逐句核对你的原意与 `_xiaojun` 的理解、盯项目锚点、三类硬伤打断、忙时转述状态 | 写状态、改需求、技术裁决、代码审计、阻断交付、出报告 |
| `_watch` | 沟通监察（只读旁路） | 每日审核全链路沟通、汇总当日账目、出唯一一份固定格式日报、只对你说话 | 写状态、改数字、技术裁决、代码审计、阻断交付、打断对话 |

`_xiaojun` 还有一层参谋职能（不新增 agent）：新需求先给 `L1` 三行意见，复杂度 ≥4 出
`L2` 决策简报，每周出 `L3` 周期态势。见 `protocols/staff.md`。

主链路：

```text
用户
  -> _xiaojun 编译任务与最小充分上下文
  -> _pm 输出需求契约
  -> _lead 输出技术方案
  -> _dev 实现并提交测试证据
  -> _tom 做代码审计、验收和流程审计
  -> _xiaojun 汇总并回报用户
```

硬件改造分支：

```text
用户
  -> _xiaojun 识别设备与目标
  -> _hw 设备评估 + 开源方案调研
  -> _pm 契约（如产品化）
  -> _lead 家庭网络/局域网刷入架构
  -> _dev 宿主脚本/ADB 自动化
  -> _hw 刷入 + 验证 + 回滚
  -> _tom 安全/供应链/法律/回滚审计
  -> _xiaojun 汇总
```

派发上面任何一步之前，如果这一步要使用设备地址或端口，先过连通卡门禁（`protocols/network.md`）。没有 15 分钟内的本机卡，不得派发。

发布运维分支：

```text
用户
  -> _xiaojun 认出已登记入口
  -> _ship 只跑登记命令，写 artifacts/release/REL-<task>.md
  -> _xiaojun 汇总
```

入口还不存在，或要改命令、目标、签名方式：先 `_dev`（失败测试先行），再 `_tom`，通过后才交给 `_ship`。入口没改的重复发布，不等 `_tom`。设备名单只写在技能和脚本里。见 `protocols/release.md`。

决策权边界：

- 做什么、为什么、优先级：`_pm`
- 怎么做、架构边界、接口：`_lead`
- 具体实现、测试写法、局部重构：`_dev`
- 审计结论、风险定级、PASS/FAIL：`_tom`
- 设备评估、固件选择、刷入/回滚方案：`_hw`
- 跑已登记的发布入口：`_ship`
- 任务排序、路由、上下文、升级：`_xiaojun`
- 语义对齐、项目锚点核对：`_mirror`（只判"是不是这件事"，不判好坏）
- 沟通顺畅度、每日账目汇总、日报：`_watch`（只对你说，不参与派发）
- 不可逆操作、高危风险接受、合规、预算、业务取舍、审美和个人偏好：用户

旁路（不参与派发）：

```text
用户 <--> _xiaojun
              | 轮末自检
           _mirror  -> 有硬伤：打断本轮
                    -> 无硬伤：只写 ALIGNMENT.jsonl
                    -> 你问状态：转述事实，不拍板

每天 22:10  _tom    -> 写 LEDGER.jsonl（只有数字）
每天 22:30  _watch  -> 读账 + 读当天对话，写 artifacts/daily/DAILY-YYYYMMDD.md
                    -> 只对你说话，不改数字、不阻断
```

项目产物：

```text
<repo>/.xiaojun/
  ACTIVE_CONTEXT.md
  STATE.md
  DECISIONS.jsonl
  ALIGNMENT.jsonl
  LEDGER.jsonl
  CHECKPOINT_INDEX.jsonl
  checkpoints/
  artifacts/
    requirements/REQUIREMENT_CONTRACT.md
    designs/TECH_DESIGN.md
    implementations/IMPLEMENTATION_REPORT.md
    reviews/REVIEW_REPORT.md
    research/RESEARCH-<topic>.md
    alignment/ALIGNMENT-<task>.md
    daily/DAILY-YYYYMMDD.md
    hardware/HARDWARE_ASSESSMENT.md
    hardware/FLASH_PLAN.md
    release/REL-<task>.md
  retrospectives/
  memory/
    LESSONS.jsonl
    METRICS.jsonl
    candidates/
```

## 3. 首次安装

如果本机还没安装：

```bash
~/xiaojun-coordinator/install.sh
```

它会为三个 CLI 建立 `xiaojun-coordinator` 技能软链，并检查 agent 入口。

确认入口存在：

```bash
for cli in .claude .codebuddy .grok; do
  for name in _xiaojun _mirror _watch _pm _lead _dev _tom _hw _ship; do
    test -f "$HOME/$cli/agents/$name.md" || echo "missing: $cli/$name"
  done
done
```

## 4. 在项目里初始化

在项目根目录执行，或在项目任意子目录执行；脚本会自动找 git 根目录：

```bash
~/xiaojun-coordinator/init-project.sh
```

脚本可重复执行，不会覆盖已有 `STATE.md`、决策或产物。它只补缺失目录和文件。

## 5. 四个 CLI 的启动方式

四个 CLI 已经配成默认启动即 `_xiaojun`，直接敲命令即可，不用再加参数：

| CLI | 配置位置 | 机制 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` 的 `agent` | 主会话即 `_xiaojun` |
| CodeBuddy | `~/.codebuddy/settings.json` 的 `codebuddy.mainAgent.default` | 主会话即 `_xiaojun` |
| Grok Build | `~/.grok/config.toml` 的 `[agent] name` | 主会话即 `_xiaojun` |
| Codex | `~/.codex/AGENTS.md` | 读正本扮演，无子代理 |

下面的 `--agent` 写法仍有效，用来临时换身份或临时绕开默认值。
`_xiaojun` 自己也会放行小例外：闲聊、事实问答、单条只读命令、翻译改写格式化直接答，
不建任务图；一旦涉及改代码、多步交付或查证就回到团队流程。

### Claude Code

```bash
cd /path/to/project
claude --agent _xiaojun
```

无头模式：

```bash
claude --agent _xiaojun -p "读取 .xiaojun 状态，继续当前任务"
```

### CodeBuddy

```bash
cd /path/to/project
codebuddy --agent _xiaojun
```

无头模式：

```bash
codebuddy --agent _xiaojun -p "读取 .xiaojun 状态，继续当前任务"
```

CodeBuddy 无头模式使用工具前需要预授权。优先使用默认权限模式；不要在日常项目中
用 `-y` 跳过权限，除非你明确知道仓库和命令都是可信的。

### Grok Build

```bash
cd /path/to/project
grok --agent _xiaojun
```

无头模式：

```bash
grok --agent _xiaojun -p "读取 .xiaojun 状态，继续当前任务"
```

如果当前 CLI 版本不支持 `--agent`，在会话中直接说：

```text
使用 xiaojun-coordinator 技能，以 _xiaojun 身份协调这个任务。
```

### Codex

```bash
cd /path/to/project
codex                    # 默认按 ~/.codex/AGENTS.md 以 _xiaojun 身份工作
codex exec "读取 .xiaojun 状态，继续当前任务"
```

Codex 没有子代理，`_pm`、`_lead`、`_dev`、`_tom`、`_hw`、`_ship` 以角色顺序推进，
回复里标明当前角色，不冒充并行会话。

## 6. 推荐调用方式

默认只调用 `_xiaojun`。由它决定何时调用 `_pm`、`_lead`、`_dev`、`_tom`、`_hw`、`_ship`。

只有在排查单个角色问题时，才直接调用成员：

```bash
claude --agent _pm
claude --agent _lead
claude --agent _dev
claude --agent _tom
claude --agent _hw
```

CodeBuddy 和 Grok Build 把 `claude` 换成对应命令即可。

## 7. 标准工作流

1. 初始化项目状态。
2. 用 `_xiaojun` 启动任务，给出目标、非目标、验收标准和约束。
3. `_xiaojun` 编译 Context Packet 并分派。
4. `_pm` 写需求契约，`_lead` 写技术方案，`_dev` 先写失败测试再实现。
5. `_tom` 独立审计和验收，失败则退回对应 owner。
6. `_xiaojun` 汇总，写 checkpoint，推动复盘和经验入账。
7. 任务关闭前检查清理债务和 `DONE` 门禁。

## 7.1 没有最佳方案时

团队不能把“没有最佳方案”“只能这样”“没人做过”当结论。`_xiaojun` 必须牵头
进入先例调研：

1. 写清决策问题和什么证据会改变结论。
2. 查官方文档、规范、源码、Issue/PR、RFC、Release Notes、同类产品和社区讨论。
3. 30–60 分钟快速扫描，至少 3 个独立来源；找不到也记录查询范围和负证据。
4. 报告写入 `.xiaojun/artifacts/research/RESEARCH-<topic>.md`。
5. 回灌 `ACTIVE_CONTEXT.md`、Context Packet 和决策账本，相关 owner 重新 ACK。
6. 回到主链路继续执行，不能停在“调研过了”。

把“一定有人做过类似的事”作为强假设，但必须用证据证实或证伪，不能编造链接、
Issue 号、版本或“没人做过”的结论。详见 `protocols/research.md`。

硬件类设备包括路由器、光猫、Redmi/小米电视、小米音箱等；具体能不能改，
以型号、硬件版本、区域版本和恢复路径为准，不按品牌一概而论。

## 8. 跨 CLI 切换

同一 CLI、同一件事，不要新开一场：

| CLI | 接着做 |
|---|---|
| Claude Code | `claude --resume <名字>`，最近一场用 `claude --continue` |
| Grok Build | `grok -c`，或 `grok --resume <id>` |
| CodeBuddy | `codebuddy --resume`，或 `codebuddy -c` |
| Codex | `codex resume --last` |

无关的新任务用 `/clear` 或 `/new`。

换到另一个 CLI 之前，让当前会话重写卡上的两个锚：

```text
重写 ACTIVE_CONTEXT.md 头上的 state_version 和 last_decision_id，然后停。
不要复述账本。
```

到下一个 CLI 后：

```text
按 SKILL.md 的启动节接棒。只核对卡上的 state_version 和 last_decision_id。
两个锚一致就按卡上的下一步做，不要读 STATE 正文和决策全文。
```

这是本地规则，不是四家的官方最佳实践，也还没有计时。进程号对不上不算卡失效。
`grok import` 不作为默认接棒方式。

规则：

- 同一时间只允许一个 CLI 持有写租约。
- `.xiaojun/LEASE` 存在且心跳未超过 30 分钟时，其他 CLI 只读。
- 异常接管必须记录 `DEC`。
- 旧聊天记录不是事实源，文件和账本才是。

## 9. 可以直接复制的话术

### 启动一个任务

```text
使用 _xiaojun 协调这个任务：
目标：...
非目标：...
验收标准：...
约束：TDD 测试优先；奥卡姆剃刀；最小用户干预。

技术方案和分工由你与 _pm/_lead/_dev/_tom 协商决定，并记录决策。
只在不可逆操作、高危风险、合规、预算、业务取舍、审美和个人偏好时问我。
```

### 查看状态

```text
读取 .xiaojun 状态，输出：当前目标、state_version、活跃任务、当前 gate、
阻塞项、Top 3 风险、需要我决定的事项。不要改代码。
```

### 继续任务

```text
读取 ACTIVE_CONTEXT.md、STATE.md 和最新 checkpoint，
继续 TASK-...；先复述硬锚点，不要扩大范围。
```

### 请求审计

```text
让 _tom 对本任务做代码审计和流程审计：
逐条验收、TDD/奥卡姆/清理门禁、证据、PASS/FAIL、退回对象。
不要代写功能代码。
```

### 没有最佳方案时

```text
现在团队没有有证据的最佳方案。不要停工，也不要凭感觉定案。
由 _xiaojun 牵头开 RESEARCH：写清决策问题，分配 _pm/_lead/_dev/_tom 调研，
优先找官方文档、源码、Issue/PR、RFC、同类产品和社区讨论；
30–60 分钟快速扫描，至少 3 个独立来源，找不到也记录负证据。
结论写入 .xiaojun/artifacts/research/，更新 Context Packet，相关 owner 重新 ACK 后继续执行。
```

### 硬件改造/刷机

```text
我有一台 <品牌/型号>，硬件版本 <...>，当前固件 <...>。
目标：<去广告/旁路由/换启动器/自定义固件/...>；优先级：稳定 > 功能。
请 _xiaojun 协调 _hw 先做设备评估和开源方案调研，不要直接刷。
输出：候选固件、设备适配证据、风险等级、备份/回滚方案、
局域网/ADB/fastboot 刷入步骤和验证清单。
H2/H3 操作先让 _tom 审计，再逐项给我确认。
只处理我自有或书面授权的设备。
不处理改 IMEI/MAC、RF 功率、绕过计费/DRM、租赁锁或未授权设备。
```

### 任务收尾

```text
关闭任务前完成：checkpoint、RETRO、最多 3 条 LES 候选、指标记录、清理检查。
由 _tom 复核经验，_xiaojun 入账；没有改善就回滚。
```

### 出今天的日报

```text
按 protocols/daily.md 出今天的日报。
先让 _tom 补 22:10 的账（只写 LEDGER.jsonl 一行，只有数字），
再由 _watch 读这行账和今天的对话，写 .xiaojun/artifacts/daily/DAILY-<日期>.md。
五段固定结构，末尾带 JSON 块；通道总评取最差一行，不取平均。
账和审计对不上就标 MISMATCH，不要改数字。
```

### 让 _watch 查沟通问题

```text
让 _watch 查一遍最近的沟通质量：_xiaojun 给我的回复有没有没听懂就先答的、
理解偏的；交接有没有漏验收标准；退回有没有说清复现和对象。
按 C1–C8 固定代码列，每条带原句和证据路径，不要打分。
只出报告，不打断，不改状态。
```

## 10. 最小干预边界

以下事项 agent 应自行协商并执行，不需要问你：

- 任务拆分、路由、重试和上下文切片。
- 技术选型、实现路径、测试写法、局部重构。
- 质量门失败后的返工路径。
- 低风险范围澄清和默认方案。

以下事项必须问你：

- 不可逆操作。
- 高危风险接受。
- 合规、法律、漏洞披露。
- 预算或周期重大变化。
- 业务优先级冲突。
- 审美、文案和个人偏好。
- 硬件 H2/H3 刷机计划、保修/停机取舍和可能变砖的风险。

## 11. 自我学习

每个关闭任务都要复盘，或明确记录“无需复盘”的理由。

- `candidate`：单任务观察，必须有证据。
- `validated`：至少 2 个独立任务复现，或一次可重复实验加 `_tom` 复核。
- `adopted`：连续 2 次使用无回归、收益大于成本、`_tom` PASS、`_xiaojun` 入账。
- `deprecated`：失效、被替代或复审过期。

角色不能批准自己的规则；`_tom` 的审计规则变更必须你批准。
项目内规则不能直接污染全局 playbook；跨项目规则至少 2 个项目复现，或你批准。

## 12. 排障

### 找不到 agent

```bash
~/xiaojun-coordinator/install.sh
ls ~/.claude/agents/_xiaojun.md
ls ~/.codebuddy/agents/_xiaojun.md
ls ~/.grok/agents/_xiaojun.md
ls ~/.codebuddy/agents/_watch.md
```

### 找不到 `_watch` 或 `_watch` 不看你的项目

`_watch` 只读 `<repo>/.xiaojun/` 下的文件，读不到就出不了报告：

```bash
ls <repo>/.xiaojun/LEDGER.jsonl
ls <repo>/.xiaojun/MESSAGES.jsonl
ls <repo>/.xiaojun/artifacts/daily/
```

缺 `LEDGER.jsonl` 或 `artifacts/daily/` 说明项目是用旧版脚本初始化的，重跑
`init-project.sh` 补齐（已存在的文件会保留）。

### 今天没有 `DAILY-*.md`

先分清两种情况：

- 22:30 过后还没出：agent 只在会话中运行，没有会话就没有结算。直接说
  「按 protocols/daily.md 出今天的日报」，两个角色会按 `late` 模式补出，文件里写真实生成时间。
- 22:30 之前问：当天还没到截止线，属于正常。

### 账目和审计对不上（`MISMATCH`）

`_watch` 的日报标了 `MISMATCH` 时，不要让它改数字：

```text
让 _tom 复核当天 LEDGER 行，错了就追加一行带 corrects 指向旧行；
不要改旧行。再由 _watch 出修订条目。
```

### 连续几天没看日报

`_watch` 会按失败条件自我降级为周报，并记 `DEC`。想恢复每天出，直接说
「日报恢复每日出」，由 `_xiaojun` 记一条决策。

### 找不到技能

```bash
ls -l ~/.claude/skills/xiaojun-coordinator
ls -l ~/.codebuddy/skills/xiaojun-coordinator
ls -l ~/.grok/skills/xiaojun-coordinator
```

### 项目没有 `.xiaojun/`

```bash
~/xiaojun-coordinator/init-project.sh
```

### 两个 CLI 同时写入

先检查 `.xiaojun/LEASE`。如果心跳超过 30 分钟，可以接管，但必须记录 `DEC`。

### Grok 看不到 agent

```bash
grok inspect --json | jq '.agents[] | select(.name | test("^_(xiaojun|mirror|watch|pm|lead|dev|tom|hw)$"))'
```

### 无头模式被本机 hook 或沙箱拦截

改用交互模式启动。先确认配置和入口没有问题，再排查 CLI 自身的 hook、权限或网络限制。

## 13. 不要做

- 不要同时让两个 CLI 写同一个 `.xiaojun/`。
- 不要删除 `.xiaojun/`、审计证据、checkpoint 或复盘。
- 不要让 `_dev` 绕过 `_tom` 自行宣布 PASS。
- 不要让 `_hw` 在没有备份、回滚路径和 H2/H3 审批时刷机。
- 不要绕过 TDD、奥卡姆或清理门禁。
- 不要让成员自行 spawn 其他成员；统一经 `_xiaojun`。
- 不要把“没人做过/没有最佳方案”当结论；先调研并记录负证据。
- 不要在未明确要求时提交 Git、合并、发布或推送。
- 不要把完整聊天记录当上下文；用文件、产物和 checkpoint 交接。
