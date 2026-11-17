# IMPLEMENTATION REPORT

- `change_id`: CHG-YYYYMMDD-NNN
- `owner`: `_dev`
- `contract_ref`: REQ-YYYYMMDD-NNN
- `design_ref`: DES-YYYYMMDD-NNN
- `task_id`: TASK-YYYYMMDD-NNN
- `state_version`: 1

## 0. 完成状态卡

```text
state: SELF_CHECKED | PARTIAL | NOT_VERIFIED
done:
evidence: AC-1 → <证据类型> → <路径或命令> → <我看到的输出摘要>
not_done:
known_issues:
verify:
next_owner: _tom
verification_level: L1 | L2 | L3 | L4 | L5
scope_check: clean | no_ledger | <命中路径与解释>
```

状态只能填 `SELF_CHECKED` / `PARTIAL` / `NOT_VERIFIED`；`VERIFIED` 由 `_tom` 给，
`ACCEPTED` 由用户或 `_pm` 给。拿不准就填 `NOT_VERIFIED`。

## 1. 改动摘要

## 2. 变更文件

| 文件 | 变更 | 对应验收标准 |
|---|---|---|
|  |  |  |

## 3. TDD 证据

- RED：完整失败命令 + 失败输出原文。
- GREEN：同一命令 + 通过输出原文。
- REFACTOR：改了什么 + 回归命令与结果。
- 例外：无 / 原因 + `DEC` 编号。

只写「加了测试」不算证据，必须有输出原文。

## 4. 验收标准映射

| 验收标准 | 实现 | 证据（命令或路径） | 实际层级 | 状态 |
|---|---|---|---|---|
| AC-1 |  |  | L? | PASS / FAIL / 未验 |

状态只能是 `PASS` / `FAIL` / `未验`；`未验` 必须同时出现在 `not_done`。

## 5. 验证层级

| 层级 | 是否覆盖 | 证据 |
|---|---|---|
| `L1` 编译/类型 |  |  |
| `L2` 单测 |  |  |
| `L3` 组件集成 |  |  |
| `L4` 真实链路（真发真收 + 对端回执） |  |  |
| `L5` 失败路径（凭证缺失/超时/重复/断网） |  |  |

- 涉及消息、网络、硬件、第三方 API：`L4` 未覆盖，状态最高 `PARTIAL`。
- 只有 `L2`，状态最高 `NOT_VERIFIED`。

## 6. 前置条件核对

| 条件 | 状态 | 怎么验的 |
|---|---|---|
| 凭证 / 密钥可用 | 已验 / 未验 |  |
| 会话 / 登录态有效 | 已验 / 未验 |  |
| 权限足够 | 已验 / 未验 |  |
| 对端服务在线 | 已验 / 未验 |  |
| 依赖版本符合 | 已验 / 未验 |  |

任何一项 `未验`，不得写「链路通了」。

## 7. 范围核对

- 命令：`~/xiaojun-coordinator/scripts/scope-check.sh`（已提交的改动加 `--base <ref>`）
- 退出码与输出：
- 结果：`clean` / `no_ledger` / 命中路径与解释
- 期间是否收到 `CANCEL`：
- 收到后的动作：`stop` / `revert` / 无

## 8. 风险与未完成项

## 9. 清理

- 临时文件：
- 临时分支：
- 测试数据：
- 开关/配置：
- 清理命令：
- 状态：done / debt registered

## 10. 交接

- 交给：`_tom`
- 需要 ACK：state、evidence、not_done、verify、verification_level、scope_check、state_version

## 11. 复盘

- `retro_id`：
- 复盘路径：`.xiaojun/retrospectives/RETRO-<task>.md`
- 经验候选：LES-... / 无
- 无需复盘理由：无
