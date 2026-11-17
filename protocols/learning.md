# 受控学习与自我迭代协议

## 0. 原则

学习不是让 agent 随意改自己，而是把真实项目中的经验变成可验证、可回滚的规则。

- 事实优先：没有证据的总结只能是 `candidate`。
- 最小进化：优先改 checklist 或 playbook，不新增 agent、服务、依赖。
- 不自审自签：提出者不能批准自己的规则。
- 可回滚：每条规则必须有失效条件和撤销方式。
- L0 不可自主修改：目标边界、TDD、奥卡姆、安全红线、权限和本协议只能由用户批准变更。
- 不删除历史：废弃规则标记 `deprecated`，保留证据链。
- 这是外置记忆和流程进化，不是模型权重训练；不读取 playbook 就不会生效。

## 1. 学习闭环

```text
任务完成/失败
  -> 复盘 RETRO
  -> 候选经验 LESSON(candidate)
  -> 证据复核
  -> 小范围试用
  -> 晋升 validated / adopted
  -> 注入 playbook 和 Context Packet
  -> 度量效果
  -> 保留 / 修订 / 废弃
```

任务关闭门禁：必须有 `RETRO`，或在 `STATE.md` 明确记录
`RETRO: none — 理由`。没有复盘不得 `DONE`。

## 2. 角色

| 角色 | 学习职责 |
|---|---|
| 任务 owner | 写一页 `RETRO`，提交 `LESSON` 候选和证据 |
| `_tom` | 复核证据、反例、适用范围和是否弱化门禁；做流程审计 |
| `_xiaojun` | 维护 `LESSONS.jsonl` 和 playbook 索引；控制注入量；元复盘 |
| 用户 | 只裁决 L0 变更、价值取舍、不可逆规则和高危风险 |

`_xiaojun` 只做流程与证据完整性检查，不替专业角色判断技术内容。
`_tom` 的审计规则属于安全边界，任何晋升或降级都必须由用户批准并记录 `DEC`。

## 3. 状态机

| 状态 | 进入条件 | 是否可注入 |
|---|---|---|
| `candidate` | 单个任务观察到，附证据 | 仅同任务类型，标注“未验证” |
| `validated` | 至少 2 个独立任务复现，或 1 次可重复实验 + `_tom` 复核 | 是，标注适用范围 |
| `adopted` | 连续 2 次使用无回归，收益大于成本，`_tom` pass + `_xiaojun` 记录 | 是，作为 playbook 规则 |
| `deprecated` | 失效条件出现、连续 2 次失败、被替代或复审过期 | 否 |

层级：

- 项目内 `validated` / `adopted`：只在该项目生效，存于 `.xiaojun/memory/`。
- 全局 `playbooks/`：必须跨至少 2 个项目复现，或用户明确批准并记录 `DEC`。
- 单项目规则不得直接污染全局 playbook；跨项目晋升要重写适用范围。

晋升必须回答：

1. 证据是什么，能否复现？
2. 适用范围和反例是什么？
3. 新增了什么步骤或实体，是否违反奥卡姆？
4. 预期收益用什么指标衡量？
5. 失败时如何回滚？

## 4. 复盘与审计

- 每个关闭任务只写一份 `.xiaojun/retrospectives/RETRO-<task>.md`，≤ 1 页；
  `_xiaojun` 指定唯一 owner（默认实现任务 `_dev`，纯需求任务 `_pm`，
  纯方案/spike `_lead`，纯审计 `_tom`），其他角色在交接中提供素材。
- 每个任务最多 3 条候选经验；更多时先合并，不能把复盘写成流水账。
- `_tom` 每 3 次交接或每个阶段结束做一次
  `.xiaojun/artifacts/reviews/PROCESS_AUDIT-<task>.md`。
- `_tom` 只审流程、证据和门禁，不重复代码审计结论。
- `_xiaojun` 每 10 个关闭任务或每月做一次元复盘，检查自己的路由、上下文和升级质量。
- 发现规则导致额外复杂度且无收益，立即降级或 `deprecated`。

## 5. 注入规则

`_xiaojun` 编译 Context Packet 时：

1. 只读 `ACTIVE_CONTEXT.md`、最新 checkpoint 和 `LESSONS.jsonl` 的索引字段。
2. 按 `role`、`tags`、`scope` 过滤。
3. `adopted` 最多 3 条，`validated` 最多 2 条，`candidate` 最多 1 条。
4. 只注入规则摘要、Lesson ID、状态和失效条件，不注入完整复盘。
5. 任务结束记录 `reuse_count`、`success_count`、`failure_count`。
6. 不把与当前任务无关的“历史经验”塞进上下文。

## 6. 度量

写入 `.xiaojun/memory/METRICS.jsonl`，每个关闭任务一条：

- 返工次数和返工率。
- ACK 一次通过率。
- 上下文丢失事件数。
- 漂移事件数。
- 先例调研次数和负证据数。
- 首轮验收通过率。
- 经验候选数、晋升数、回滚数。
- 清理债务数量和最老账龄。
- 周期时间。

学习有效的标准：相同任务类型的返工率、漂移率或周期时间有改善，且没有提高事故率。
没有改善就回滚。
- 先例调研结论可以作为 `candidate` 的证据；若调研推翻旧规则，旧规则标记
  `deprecated`，保留证据链。

## 7. Playbook

- 每个角色一个 `/Users/xiaojun/xiaojun-coordinator/playbooks/<agent>.md`。
- 只收录 `adopted` 规则；`validated` 只能放“试用区”。
- 每条规则带 Lesson ID、适用范围、失效条件、复审日期和回滚方式。
- 规则正文由角色提出，`_tom` 复核，`_xiaojun` 机械写入并记录决策。
- 角色不得自行把自己的规则标为 `adopted`。
- 每个角色最多 20 条 active 规则；超出先合并、降级或 `deprecated`，防止 playbook 膨胀。

## 8. 漂移纠正

触发信号：

- 目标或非目标与 `ACTIVE_CONTEXT.md` 不一致。
- 使用过期 `state_version` 或 Context Packet。
- 连续返工、超出 WIP、无 ACK 继续行动。
- 出现未授权的范围扩张或“顺手优化”。

纠正顺序：

1. 冻结任务，停止写入。
2. 写不可变 checkpoint。
3. 重新对齐目标、非目标、验收标准和当前 gate。
4. 重新编译 Context Packet 并重发。
5. 要求有效 ACK 后才恢复。
6. 记录 `DRIFT` 决策和纠正效果。
