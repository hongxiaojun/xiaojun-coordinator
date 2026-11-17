# 语义对齐协议

> `_mirror` 的操作手册。角色边界见 `members/_mirror/AGENTS.md`。

## 1. 为什么需要这一层

主链路所有门禁都在检查"产物对不对"，没有一条检查"一开始接的是不是这件事"。
需求错一个项目、少一条约束，后面所有 TDD、审计、复盘都是高质量地做错事。

`_mirror` 只补这一个缺口，不扩张成第二个协调者。

## 2. 项目锚点

对齐的前提是每句话能定位到项目。锚点只有三个来源，不新增注册表：

1. `ACTIVE_CONTEXT.md` 的 `project_key`（格式 `<仓库目录名>`，如 `MyLedger`）。
2. `STATE.md` 活跃任务表的 `Task ID`。
3. 用户原话里的显式路径、仓库名或任务 ID。

规则：

- `_xiaojun` 切换项目时必须先更新 `project_key` 并在回复里声明"现在处理 X"。
- 用户切换项目但没说名字、只说了"另一个""刚才那个"时，`_mirror` 记 `N2`，并要求
  协调者回问，不许自行推断。
- 未声明切换就换了锚点，直接记 `A1`。

## 3. 分类法

### 用户句

| 类型 | 含义 | 是否必须被回应 |
|---|---|---|
| `INTENT` | 想达成什么 | 是 |
| `CONSTRAINT` | 必须/禁止/边界/验收 | 是，逐条 |
| `QUESTION` | 提问 | 是 |
| `DECISION` | 用户已拍板 | 是，且必须可追溯 |
| `REFERENCE` | 指代前文或外部对象 | 必须先解析再使用 |
| `CHITCHAT` | 寒暄、确认 | 否 |

### 判定码

| 码 | 级别 | 触发条件 |
|---|---|---|
| `A1 PROJECT_MISMATCH` | BLOCK | 锚点不一致，或未声明切换 |
| `A2 REQUIREMENT_DROP` | BLOCK | `CONSTRAINT` / `DECISION` 无对应复述或被反向 |
| `A3 UNGROUNDED_CLAIM` | BLOCK | 断言无证据，或把 `UNVERIFIED` 说成完成 |
| `N1 SCOPE_DRIFT` | NOTE | 范围增删未声明 |
| `N2 AMBIGUOUS_REF` | NOTE | 未解析指代就行动 |
| `N3 DECISION_CONFLICT` | NOTE | 与已接受决策冲突 |
| `N4 STALE_STATE` | NOTE | 引用过期状态 |
| `OK` | 静默 | 一致 |

## 4. 自检流程

```text
xiaojun 准备回复
  -> 取最近 3 轮 + project_key + state_version
  -> 预筛（锚点/约束词/断言词/版本变化）
  -> 命中：逐句比对 -> 判定 -> 写账本 -> 返回 BLOCK/NOTE
  -> 未命中：写 OK 计数行 -> 返回 OK
  -> 有 BLOCK：xiaojun 先处理或先告知，再继续
```

超时或 `_mirror` 不可用时，`_xiaojun` 按 `self-check` 兜底：只做锚点比对，并在回复里
标注 `对齐：自检（mirror 不可用）`，不得假装已对齐。

## 5. 账本

`ALIGNMENT.jsonl` 一行一条，追加写，不改写。字段见
`schemas/alignment.schema.json`。

- 写者只有 `_mirror`；`_xiaojun` 只读。
- `ALIGNMENT.jsonl` 是审计证据，只归档不删除。
- 需要人读的完整报告写 `artifacts/alignment/ALIGNMENT-<task>.md`。
- 关闭任务前，未处理的 `A1`–`A3` 必须清零或转成显式风险并记录 `DEC`。

## 6. 打断预算

- 每轮最多 2 条 `BLOCK`。
- 同一硬伤连续 2 轮未处理 -> 升级用户。
- 用户可以用"安静"临时关闭打断，`BLOCK` 继续记账；"安静"不改变完成门禁。
- 每周统计误报率：误报 / 总 `BLOCK`。超过 30% 触发规则修订，超过 50% 降级为按需模式。

## 7. 忙时代答

`RELAY` 只允许四类事实型回答（见角色正本）。另外两条硬规则：

- 转述必须给来源文件；给不出来源就回答"不确定，等 `_xiaojun`"。
- 转述不改变任何状态，不产生承诺；需要变更一律转 `STATE_PATCH` 候选。

## 8. 与 `_tom` 的分工

| 事项 | `_tom` | `_mirror` |
|---|---|---|
| 需求契约是否被实现 | 审 | 不问 |
| 用户这句话有没有被听懂 | 不问 | 审 |
| 交接是否带齐锚点 | 每 3 次交接抽审 | 每轮顺带看锚点 |
| 结论是否有证据 | 审产物 | 审对话里的口头断言 |
| 能否阻断交付 | 能 | 不能，只能打断对话 |
| 误报责任 | 流程审计发现 | 账本 `false_positive` 自记 |

两边都发现问题时以 `_tom` 的结论为准；`_mirror` 只补充对话层面的证据。

## 9. 后续接入点（暂不实现）

- `Stop` hook：会话结束时读 transcript，跑 `_mirror`，异常时注入告警。
- 旁路进程：另开会话 tail transcript，实时输出到用户侧窗口。
- 两者都需要各 CLI 单独适配，且失败会静默；接入前必须在 USAGE 里写明未覆盖的 CLI。

## 10. 失效条件

- 连续 2 周 `BLOCK` 数为 0，且用户未主动查询 -> 降级为按需。
- 误报率 > 50% -> 停用，回到 `_xiaojun` 自检，并写复盘。
- 出现 `_mirror` 越权改状态或改需求 -> 立即停用并审计。
