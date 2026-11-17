# ALIGNMENT — <task_id>

> `_mirror` 输出。逐句对齐报告，只描述"用户说的是不是这件事"，不评价方案好坏。

## 0. 结论

- 判定：`BLOCK` / `NOTE` / `OK`
- 硬伤数：A1 __ / A2 __ / A3 __
- 打断：是 / 否
- `project_key`：
- `state_version`：
- 覆盖轮次：最近 __ 轮

## 1. 项目锚点

| 来源 | 锚点 | 值 |
|---|---|---|
| 用户原话 |  |  |
| `ACTIVE_CONTEXT` | `project_key` |  |
| `STATE` | `Task ID` |  |
| 协调者输出 |  |  |

锚点是否一致：是 / 否（不一致即为 A1）

## 2. 逐句对齐

| # | 用户原句 | 类型 | 协调者对应句 | 判定 | 证据 |
|---|---|---|---|---|---|
| 1 |  | `CONSTRAINT` |  | `OK` |  |
| 2 |  |  |  |  |  |

类型：`INTENT` / `CONSTRAINT` / `QUESTION` / `DECISION` / `REFERENCE` / `CHITCHAT`
判定：`A1` / `A2` / `A3` / `N1` / `N2` / `N3` / `N4` / `OK`

## 3. 硬伤

### A2 `REQUIREMENT_DROP`

- 用户原句：
- 协调者复述：
- 缺口：
- 建议处理：
- 处理结果：待处理 / 已澄清 / 已升级 / 已修正

## 4. 待观察

- `N1`：
- `N2`：
- `N3`：
- `N4`：

## 5. 忙时代答记录

| 时间 | 用户问题 | 回答摘要 | 来源文件 | 是否越权 |
|---|---|---|---|---|
|  |  |  |  | 否 |

## 6. 账本行

```json
{
  "alignment_id": "ALN-YYYYMMDD-NNN",
  "task_id": "TASK-YYYYMMDD-NNN",
  "project_key": "",
  "created_at": "",
  "state_version": 1,
  "turns_covered": 3,
  "items": [],
  "summary": { "blocks": 0, "notes": 0, "ok": 0 },
  "action": "silent",
  "escalated": false,
  "false_positive": false
}
```

## 7. 备注

- 本轮未自检的理由（如无则写"无"）：
- 预筛命中项：
