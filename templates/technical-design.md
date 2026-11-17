# TECHNICAL DESIGN

- `design_id`: DES-YYYYMMDD-NNN
- `version`: 1
- `owner`: `_lead`
- `contract_ref`: REQ-YYYYMMDD-NNN
- `task_id`: TASK-YYYYMMDD-NNN
- `state_version`: 1

## 0. 完成状态卡

```text
state: SELF_CHECKED | PARTIAL
done:
evidence:
not_done: 未定的接口、未验的前置条件
known_issues:
verify:
next_owner: _dev
scope_check: 不涉及
```

## 1. 需求映射

| 验收标准 | 技术实现 | 验证方式（可跑命令） | 目标层级 |
|---|---|---|---|
| AC-1 |  |  | `L?` |

验收标准与验证方式必须一一对应，无遗漏、无多出。

## 2. 架构边界

## 3. 接口与数据契约

签名、字段、类型写全，不留「待定」。

## 4. 错误处理与安全边界

## 5. 测试策略

- 单元测试（`L1`–`L2`）：
- 集成 / 组件（`L3`）：
- 真实链路（`L4`）：怎么证明真发真收、对端回执从哪看。
- 失败路径（`L5`）：凭证缺失、超时、重复投递、断网，各怎么造。
- 消息、网络、硬件、第三方 API 类任务，`L4` 与 `L5` 不得留空。

## 6. 前置条件清单

| 条件 | 怎么验 | 谁负责 |
|---|---|---|
| 凭证 / 密钥 |  |  |
| 会话 / 登录态 |  |  |
| 权限 |  |  |
| 对端服务在线 |  |  |
| 依赖版本 |  |  |

## 7. 任务拆解与 Ownership

| Task | Owner | 文件/模块 | 依赖 | 验收 | 目标层级 |
|---|---|---|---|---|---|
|  |  |  |  |  | `L?` |

## 8. 风险、取舍与回滚

## 9. 不做项

用户已取消的范围写在这里，附 `scope_id`；不得未记录就划掉。

## 10. 交接

- 交给：`_dev`
- 需要 ACK：design version、file ownership、test plan、verification_level、state_version
- 未决问题（阻塞 / 不阻塞）：

## 11. 技术先例调研

- Research ID：
- 官方文档/源码/Issue：
- 约束匹配与差异：
- 未找到先例时的负证据：
