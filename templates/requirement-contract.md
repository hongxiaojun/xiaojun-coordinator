# REQUIREMENT CONTRACT

- `contract_id`: REQ-YYYYMMDD-NNN
- `version`: 1
- `owner`: `_pm`
- `task_id`: TASK-YYYYMMDD-NNN
- `state_version`: 1

## 0. 完成状态卡

```text
state: SELF_CHECKED | PARTIAL
done:
evidence:
not_done: 未与用户确认的条目
known_issues:
verify:
next_owner: _lead
scope_check: 不涉及
```

## 1. 目标

## 2. 非目标

已被用户取消的范围也写在这里，附 `scope_id`。

## 3. 用户与场景

## 4. 验收标准

| ID | 标准 | 判定方式（命令或一步操作） | 目标层级 |
|---|---|---|---|
| AC-1 |  |  | L? |
| AC-2 |  |  | L? |

- 判定方式必须是别人 30 秒内能跑的一条命令或一步操作，不能写「功能正常」「体验良好」。
- 涉及消息、网络、硬件、第三方 API 的标准，目标层级至少 `L4`，并另列一条 `L5`。
- 写不出判定方式的条目，标为未决问题，不进本表。

## 5. 优先级与依赖

- 优先级：P0 / P1 / P2
- 依赖：
- 截止：

## 6. 风险与约束

## 7. 未决问题

| Question ID | 问题 | 需要谁 | 默认动作 | 阻塞开工 |
|---|---|---|---|---|
|  |  |  |  | 是 / 否 |

## 8. 交接

- 交给：`_lead`
- 需要 ACK：goal、scope、non_goals、acceptance、state_version
- 产物版本：

## 9. 先例与竞品调研

- Research ID：
- 同类产品/社区诉求：
- 未找到先例时的负证据：
