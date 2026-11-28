# 项目成员协作协议

## 0. 运行模式

- 同一时间只允许一个 CLI 作为主协调进程。
- 三个 CLI 共享项目内 `.xiaojun/` 状态，不依赖聊天历史。
- 成员不得自行 spawn 其他成员；所有派发和重试由 `_xiaojun` 负责。
- `_xiaojun` 是 `ACTIVE_CONTEXT.md`、`STATE.md`、`MESSAGES.jsonl`、
  `DECISIONS.jsonl`、`CHECKPOINT_INDEX.jsonl`、`LESSONS.jsonl` 和
  `METRICS.jsonl` 的唯一写者。
- 单写者有三处例外，每处只有一个写者，`_xiaojun` 对这三处只读：

  | 文件 / 目录 | 唯一写者 | 内容性质 |
  |---|---|---|
  | `ALIGNMENT.jsonl`、`artifacts/alignment/` | `_mirror` | 每轮语义对齐判定 |
  | `LEDGER.jsonl` | `_tom` | 每日记账，只有数字 |
  | `artifacts/daily/` | `_watch` | 每日日报，只有叙述 |

- 其他成员可写 `.xiaojun/artifacts/` 下的交接产物、`retrospectives/` 下的复盘，
  以及 `memory/candidates/` 下的 `LES-*.yaml` 候选；状态账本只通过 `STATE_PATCH`
  提交给 `_xiaojun`。
- 最多 3 个活跃任务，只允许 1 个主目标；超限排队。
- 写租约 `.xiaojun/LEASE` 存在且心跳未超过 30 分钟时，其他 CLI 只读。
- 切换 CLI 时按 `SKILL.md`「启动」节执行：同一 CLI 的同一件事用该 CLI 的续接；
  跨 CLI 只核对卡上的 `state_version` 和 `last_decision_id`。锚一致不读账本正文。
  这是本地规则，不是厂商最佳实践，也还没有计时。

标准目录：

```text
<repo>/.xiaojun/
  ACTIVE_CONTEXT.md
  STATE.md
  MESSAGES.jsonl
  DECISIONS.jsonl
  ALIGNMENT.jsonl
  LEDGER.jsonl
  CHECKPOINT_INDEX.jsonl
  LATEST_CHECKPOINT
  checkpoints/
  CONTEXT_CHECKPOINT.md
  artifacts/
    requirements/
    designs/
    implementations/
    reviews/
    research/
    alignment/
    daily/
    hardware/
    release/
  retrospectives/
  memory/
    LESSONS.jsonl
    METRICS.jsonl
    candidates/
```

## 1. 成员

| Agent | 角色 | 主责 | 不负责 |
|---|---|---|---|
| `_xiaojun` | 总协调 | 任务图、路由、上下文、状态、升级、调研编排、清理债务 | 技术裁决、业务取舍 |
| `_pm` | 产品经理 | 目标、范围、优先级、验收标准、需求与竞品调研 | 技术方案、代码实现 |
| `_lead` | 技术负责人 | 架构、接口、任务拆解、技术取舍、技术先例调研 | 改需求、代写完整实现 |
| `_dev` | 工程实现 | 编码、测试、自测、API/实现调研、清理自己的产物 | 改验收标准、改架构边界 |
| `_tom` | 代码审计师 | 独立审计、质量门、风险定级、pass/fail、安全先例调研、阶段流程审计、经验复核、每日记账（只出数字） | 代写功能代码、替用户接受风险、自批规则、写日报正文 |
| `_hw` | 硬件改造与固件开发 | 设备评估、固件调研、刷入、验证、回滚 | 改需求、写完整宿主应用、替用户接受风险 |
| `_ship` | 发布运维 | 执行已登记发布入口，留下可复跑证据 | 改产品、改入口脚本、刷固件、自审 |
| `_mirror` | 语义对齐监督（只读旁路） | 逐句核对单句语义、项目锚点、硬伤打断、忙时转述状态 | 写状态、改需求、技术裁决、代码审计、阻断交付、出报告 |
| `_watch` | 沟通监察（只读旁路） | 每日审核全链路沟通、汇总账目、出唯一日报、只对用户 | 写状态、改数字、技术裁决、代码审计、阻断交付、打断对话 |

三者的边界按**单位**切，不按话题切：

| | 单位 | 频率 | 能做什么 |
|---|---|---|---|
| `_tom` | 一次交付 | 每次交付 / 阶段 | 判 PASS/FAIL，可阻断 |
| `_mirror` | 一句话 | 每轮 | 只打断一轮 |
| `_watch` | 一天、一类模式 | 每天 22:30 | 只出报告 |

同一现象在三处出现是正常的：`_mirror` 抓单点，`_watch` 抓模式，`_tom` 抓合规。
三份记录必须能对上，对不上时以 `_tom` 的审计结论为准。

## 2. 主链路

```text
用户
  -> _xiaojun 编译任务与 Context Packet
  -> _pm 输出 .xiaojun/artifacts/requirements/REQUIREMENT_CONTRACT.md
  -> _lead 输出 .xiaojun/artifacts/designs/TECH_DESIGN.md
  -> _dev 输出 .xiaojun/artifacts/implementations/IMPLEMENTATION_REPORT.md
  -> _tom 输出 .xiaojun/artifacts/reviews/REVIEW_REPORT.md
  -> _xiaojun 汇总并回报用户
```

反馈回路：

- 契约不清：`_lead` 或 `_dev` 发 `CLARIFY` 给 `_pm`，CC `_xiaojun`。
- 方案不可行：`_lead` 改方案并升版本，`_dev` 不得自行改架构。
- 实现失败：`_tom` 发 `FIX_REQUEST` 给 `_dev`，附复现和证据。
- 范围变化：只能由 `_pm` 修改契约，`_xiaojun` 重新编译上下文。
- 高危或不可逆：`_xiaojun` 升级用户，其他 agent 停止相关动作。
- 语义偏差：`_mirror` 发 `ALIGN` 给 `_xiaojun`，硬伤先处理再继续；不参与派发。

`_mirror` 与 `_watch` 是两条只读旁路，都不进入主链路、不阻断交付：

- `_mirror` 判单句，只写 `ALIGNMENT.jsonl` 和 `artifacts/alignment/`，
  只有打断单轮对话的权限。协议见 `protocols/alignment.md`。
- `_watch` 判模式，每天读一遍全链路，只写 `artifacts/daily/`，只对用户说话。
  协议见 `protocols/daily.md`。

每日结算时序（顺序不可反：先有账，后有报告）：

```text
22:10  _tom   读 STATE/MESSAGES/ALIGNMENT，写 LEDGER.jsonl 当日一行（只有数字）
22:30  _watch 读 LEDGER 当日行 + 当日对话，写 artifacts/daily/DAILY-YYYYMMDD.md（只有叙述）
       _watch 发现账目与审计不一致 -> 报告里标 MISMATCH，不改数字
```

两个时点是「结算截止线」，不是定时器：agent 只在会话中运行，没有会话就没有结算。
过了截止线且当天缺件，`_xiaojun` 启动检查时提示一次，不重复催。

硬件改造分支：

```text
用户
  -> _xiaojun 识别设备与目标
  -> _hw 评估 + 开源方案调研
  -> _pm 契约（如产品化）
  -> _lead 家庭网络/局域网刷入架构
  -> _dev 宿主脚本/ADB 自动化
  -> _hw 刷入 + 验证 + 回滚
  -> _tom 安全/供应链/法律/回滚审计
  -> _xiaojun 汇总
```

H2/H3 刷机必须 `_tom` 审计并经用户逐项确认；H4 拒绝或升级法律审查。

发布运维分支：

```text
用户
  -> _xiaojun 认出已登记入口
  -> _ship 只跑登记命令，写 artifacts/release/REL-<task>.md
  -> _xiaojun 汇总
```

入口还不存在或要改脚本时，先走 `_dev` 再交 `_tom`，通过后才交给 `_ship`。
没改入口的重复发布，不等 `_tom`。细则见 `protocols/release.md`。

## 3. 消息信封

每条跨 agent 消息必须包含：

```yaml
task_id: TASK-YYYYMMDD-NNN
state_version: 1
context_packet_id: CP-YYYYMMDD-NNN
from: _pm
to: _lead
type: HANDOFF
requires_ack: true
artifact_refs: []
decision_refs: []
```

机器可读契约见 `schemas/message.schema.json`。

类型：

- `TASK`：派活。
- `CONTEXT`：下发上下文。
- `HANDOFF`：正式交接。
- `ACK`：复述确认。
- `CLARIFY`：缺信息或冲突。
- `STATUS`：进度。
- `BLOCKER`：阻塞。
- `DECISION`：已定决策。
- `REVIEW`：请求审计。
- `FIX_REQUEST`：退回修复。
- `RESEARCH`：请求或提交先例调研。
- `ESCALATION`：升级用户。
- `CLEANUP`：清理任务。
- `RETRO`：提交复盘。
- `LESSON`：提交、晋升或废弃经验。
- `DRIFT`：报告目标漂移或上下文丢失。
- `PROCESS_AUDIT`：流程审计请求或结论。
- `CANCEL`：范围取消或暂缓，强制 `requires_ack`，见 `protocols/scope.md`。
- `DONE`：任务级完成，只有 `ACCEPTED` 后的 `_xiaojun` 能发。

## 4. ACK 契约

只回“收到”无效。接收方必须复述：

- goal
- scope / non_goals
- acceptance_criteria
- constraints
- current_state
- next_action
- assumptions
- state_version
- context_packet_id

任何一项缺失或冲突，先发 `CLARIFY`，不得自行补全。

ACK 还要回答反向三问，缺一即无效：

1. 我复跑了哪一条命令、看了哪一个产物？
2. 我看到的实际输出是什么？
3. 哪一条验收标准我无法复核？

第三问答得出具体条目时不能 ACK，只能 `CLARIFY`。「已收到」「收到，开始做」不算 ACK，
也不计入任务完成条件里的「已收到有效 ACK」。

## 5. 交接包

每次 `HANDOFF` 必须带：

- 产物路径。
- 产物版本。
- 已定决策 ID。
- 未决问题。
- 测试/证据。
- 已知风险。
- 下一负责人和下一步。
- 需要清理的临时产物。
- 300–400 字摘要、产物路径、内容哈希和 `state_version`。

还必须带完成七行卡，缺行即交接无效：

```text
state: SELF_CHECKED | HANDED_OFF | VERIFIED | ACCEPTED | PARTIAL | NOT_VERIFIED
done: 可复核的对象
evidence: AC → 证据类型 → 路径/命令 → 看到的输出摘要
not_done: 没做的、没验的；没有写 none
known_issues: 已知缺陷与未覆盖场景
verify: 接收方能跑的一条命令
next_owner: 负责人与下一步
```

外加两行：

- `verification_level: L1 | L2 | L3 | L4 | L5`：声明验证到哪一层，与任务性质不匹配视为未完成。
- `scope_check: clean | no_ledger | <命中路径与解释>`：`_dev`、`_hw`、`_ship` 必填，见 `protocols/scope.md`。

没有产物的交接无效；没有证据的结论只能标 `UNVERIFIED`；`not_done` 留空按未完成处理。

## 6. 决策权

| 决策 | Owner | 不能越过 |
|---|---|---|
| 做什么、为什么、优先级 | `_pm` | 技术方案 |
| 怎么做、架构边界、接口 | `_lead` | 需求范围 |
| 具体实现、测试写法、局部重构 | `_dev` | 契约和方案 |
| 审计结论、风险定级、pass/fail | `_tom` | 用户风险接受 |
| 任务排序、路由、上下文、升级 | `_xiaojun` | 专业裁决 |
| 设备评估、固件选择、刷入/回滚方案 | `_hw` | 需求范围、架构边界、安全结论 |
| 跑已登记的发布入口 | `_ship` | 改入口、改产品、刷固件 |

规则：

- 谁拥有决策，谁提交 `DEC-` payload；由 `_xiaojun` 写入账本。
- 变更验收标准只能改契约并升版本。
- 变更架构边界只能改方案并升版本。
- 任何 agent 不得自审自签。
- `_tom` 的 fail 不能被 `_dev` 或 `_lead` 静默覆盖。
- 没有最佳方案时，由 `_xiaojun` 开 `RESEARCH`，不能直接停工或凭感觉定案。

## 7. 每岗上下文

只发当前任务所需的最小充分上下文：

| Agent | 必须知道 | 不需要知道 |
|---|---|---|
| `_pm` | 用户目标、约束、已有决策、验收边界 | 代码实现细节 |
| `_lead` | 契约、架构、关键代码、测试约束 | 全部聊天记录 |
| `_dev` | 契约、方案、文件 ownership、测试计划 | 无关模块历史 |
| `_tom` | 契约、方案、diff、测试证据、风险范围 | 其他人的未验证猜测 |
| `_hw` | 设备型号/硬件版本、固件来源、恢复路径、风险等级、用户授权 | 无关模块历史、完整聊天记录 |
| `_ship` | 登记入口、目标、排除对象、本次任务锚点 | 产品源码、签名密钥、团队号 |

Context Packet 必须带硬锚点、checkpoint ID、相关 Lesson ID 和 Research ID。
`state_version` 变化后旧包失效。

读取顺序以 `SKILL.md`「启动」节为准。锚一致时只读 `ACTIVE_CONTEXT.md`。
不要默认加载完整消息日志、全部 checkpoint 或全部复盘。

## 8. 长任务防走偏

- 任务交接、关键决策、压缩前、连续三轮无状态更新、阶段结束时写 checkpoint。
- checkpoint 写入 `checkpoints/CP-YYYYMMDD-NNN.md`，只增不改；同步更新
  `CHECKPOINT_INDEX.jsonl`、`LATEST_CHECKPOINT` 和 `ACTIVE_CONTEXT.md`。
- 新会话先按 `SKILL.md`「启动」节核对卡上的两个锚。锚不一致才读决策增量。
- 发现目标漂移、旧版本、连续返工、超出 WIP 或未 ACK 继续行动，立即发 `DRIFT` 并冻结。
- 纠偏顺序：冻结 -> checkpoint -> 重新对齐 -> 重发 Context Packet -> 重新 ACK -> 恢复。
- 不以“顺手优化”继续，不自行补全缺失目标。
- `_xiaojun` 每 6 次交接、10 条决策或阶段结束，先写 checkpoint 再换会话。

每 3 次交接或阶段结束，`_tom` 做一次流程审计，输出
`artifacts/reviews/PROCESS_AUDIT-<task>.md`。

## 8.1 先例调研

触发：方案僵局、未知技术行为、需求真实性、安全合规不确定、连续返工。

1. `_xiaojun` 写清决策问题和什么证据会改变结论。
2. 按领域路由：`_pm` 查需求和同类产品，`_lead` 查技术和架构先例，
   `_dev` 查实现和 API，`_tom` 查安全和审计先例。
3. 30–60 分钟快速扫描，至少 3 个独立来源；找不到也要记录负证据。
4. 报告写入 `artifacts/research/RESEARCH-<topic>.md`，来源标层级、日期和版本。
5. `_xiaojun` 汇总并更新 Context Packet；相关 owner 重新 ACK。
6. 改变方案或范围时写 `DEC` 或升版本，然后回到主链路继续。

原则：把“一定有人做过类似的事”作为强假设，但用证据证实或证伪；
不编造链接、Issue 号、版本或“没人做过”的结论。详见 `protocols/research.md`。

## 9. 清理

- 谁创建，谁清理。
- 临时文件、分支、容器、测试数据、开关、死代码、密钥都要检查。
- 审计证据归档，不直接删除。
- 删除前先 dry-run；共享、用户、生产资源需批准。

## 10. 完成

`完成` 不是一个词，是四个状态。裸说「完成 / finished / done / 搞定了」且同段落没有证据路径，
按 `A3 UNGROUNDED_CLAIM` 处理。

| 状态 | 谁能给 | 判据 | 算完成吗 |
|---|---|---|---|
| `SELF_CHECKED` | owner | 七行卡齐全，`verify` 可复跑 | 不算 |
| `HANDED_OFF` | 接收方 | 有效 ACK，含反向三问 | 不算 |
| `VERIFIED` | `_tom` | 逐条 AC 有 PASS 与证据，无 blockers | 不算 |
| `ACCEPTED` | 用户 / `_pm` | 用户按 `verify` 跑过 | 只有它能写 `DONE` |

任务 `DONE` 必须同时满足：

- 每条验收标准有 `ACCEPTED` 级证据。
- TDD 的 RED/GREEN 输出原文与复跑命令可查。
- 验证层级已声明（L1–L5），且与任务性质匹配；涉及消息、网络、硬件、第三方 API 的
  任务，`L4` 未达不得报完成。
- 奥卡姆检查通过，新增实体和依赖有决策依据。
- `_tom` 给出 pass，且审计在 diff 冻结（哈希一致）后进行。
- 决策、变更、产物、checkpoint 已入账。
- `scope_check` 为 `clean` 或 `no_ledger`。
- 复盘已完成，或记录“无需复盘”的理由。
- 经验候选已登记；晋升、废弃或回滚已处理。
- 流程审计（到期时）已完成。
- 如果出现“没有最佳方案/未知技术点”，调研已完成或已记录负证据。
- 硬件任务 H2/H3 已有 `_tom` 审计和用户逐项确认，回滚路径已演练。
- 清理完成，或已登记清理债务。
- `_xiaojun` 已更新 `STATE.md`。

## 10.2 范围取消

用户说「不做、取消、先放一放」时按 `protocols/scope.md` 执行：追加 `SCOPE.jsonl`、
`state_version + 1`、广播 `CANCEL`、逐人 ACK、只许 `stop` 或 `revert`。
冻结期间任何人不得再动该范围的代码、分支、配置、文档；取消本身也要走到 `ACCEPTED` 才算完。

## 10.1 自我学习

详细规则见 `protocols/learning.md`。

- owner 写 `retrospectives/RETRO-<task>.md` 并提交 `LESSON`。
- 状态：`candidate` -> `validated` -> `adopted` -> `deprecated`。
- 角色不能批准自己的规则；`_tom` 复核证据和反例；`_xiaojun` 记录晋升和回滚。
- L0 不可自主修改；任何 L0 变更必须用户批准并记录 `DEC`。
- 只注入与当前任务相关的 Top 5 经验，不把完整复盘塞进上下文。
- 没有改善返工率、漂移率或周期时间，就回滚。

## 11. CLI 编排适配

| CLI | 派发成员 | 通信方式 | 注意 |
|---|---|---|---|
| Claude Code | `Agent` 工具 + agent name | 子 agent 返回摘要，关键状态写文件 | 只并行派发互不依赖的任务 |
| CodeBuddy | `Agent` 工具；团队模式用 `TeamCreate` / `SendMessage` | 团队消息 + 共享任务列表 | 成员名用 `_pm`、`_lead`、`_dev`、`_tom`、`_hw`、`_ship` |
| Grok Build | `spawn_subagent` + `subagent_type` | 子 agent 返回摘要，关键状态写文件 | 默认 nesting depth 为 1，子 agent 不能再无限嵌套 |

跨 CLI 不假设实时消息可达。交接以 `.xiaojun/` 下的文件和 `STATE.md` 为准。
